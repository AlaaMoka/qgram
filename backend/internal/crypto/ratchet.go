package crypto

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"fmt"
)

// RatchetSession implements a symmetric KDF chain Double Ratchet with optional PQ re-encapsulation epochs.
// Each message derives a unique one-time message key and advances the chain key so old keys cannot be reconstructed.
type RatchetSession struct {
	SessionID   string
	RootKey     []byte
	SendChain   []byte
	RecvChain   []byte
	SendCount   uint32
	RecvCount   uint32
	PQEpoch     uint32
	PQInterval  uint32 // Trigger ML-KEM re-encapsulation every N messages
}

// NewRatchetSession initializes a paired ratchet state from a hybrid shared secret.
func NewRatchetSession(sessionID string, sharedSecret []byte, pqInterval uint32) (*RatchetSession, error) {
	if len(sharedSecret) < 32 {
		return nil, errors.New("shared secret must be at least 32 bytes")
	}
	if pqInterval == 0 {
		pqInterval = 8
	}
	rootKey, err := DeriveKey(sharedSecret, nil, "qgram-ratchet-root-"+sessionID, 32)
	if err != nil {
		return nil, err
	}
	sendChain, err := DeriveKey(rootKey, nil, "qgram-ratchet-chain-a", 32)
	if err != nil {
		return nil, err
	}
	recvChain, err := DeriveKey(rootKey, nil, "qgram-ratchet-chain-b", 32)
	if err != nil {
		return nil, err
	}
	return &RatchetSession{
		SessionID:  sessionID,
		RootKey:    rootKey,
		SendChain:  sendChain,
		RecvChain:  recvChain,
		PQInterval: pqInterval,
	}, nil
}

// stepChain performs a single HMAC-SHA256 symmetric ratchet step returning (nextChainKey, messageKey).
func stepChain(chainKey []byte) ([]byte, []byte) {
	macMsg := hmac.New(sha256.New, chainKey)
	macMsg.Write([]byte{0x01})
	msgKey := macMsg.Sum(nil)

	macChain := hmac.New(sha256.New, chainKey)
	macChain.Write([]byte{0x02})
	nextChain := macChain.Sum(nil)
	return nextChain, msgKey
}

// NextSendKey advances the sender chain and returns (messageKey, counter, needsPQReEncap).
func (r *RatchetSession) NextSendKey() ([]byte, uint32, bool) {
	next, msgKey := stepChain(r.SendChain)
	r.SendChain = next
	idx := r.SendCount
	r.SendCount++
	needsPQ := r.SendCount > 0 && r.SendCount%r.PQInterval == 0
	return msgKey, idx, needsPQ
}

// NextRecvKey advances the receiver chain and returns (messageKey, counter).
func (r *RatchetSession) NextRecvKey() ([]byte, uint32) {
	next, msgKey := stepChain(r.RecvChain)
	r.RecvChain = next
	idx := r.RecvCount
	r.RecvCount++
	return msgKey, idx
}

// MixPQSecret folds a fresh ML-KEM shared secret into the root key (post-quantum post-compromise security).
func (r *RatchetSession) MixPQSecret(kemSharedSecret []byte) error {
	ikm := append(append([]byte{}, r.RootKey...), kemSharedSecret...)
	nextRoot, err := DeriveKey(ikm, r.RootKey, fmt.Sprintf("qgram-pq-epoch-%d", r.PQEpoch+1), 32)
	if err != nil {
		return err
	}
	nextSend, err := DeriveKey(nextRoot, nil, "qgram-ratchet-chain-a", 32)
	if err != nil {
		return err
	}
	nextRecv, err := DeriveKey(nextRoot, nil, "qgram-ratchet-chain-b", 32)
	if err != nil {
		return err
	}
	r.RootKey = nextRoot
	r.SendChain = nextSend
	r.RecvChain = nextRecv
	r.PQEpoch++
	return nil
}

// SealWithRatchet encrypts a message using ChaCha20-Poly1305 with the next ratcheted message key.
func (r *RatchetSession) SealWithRatchet(plaintext, aad []byte) (*Envelope, bool, error) {
	msgKey, counter, needsPQ := r.NextSendKey()
	nonce, err := randomBytes(12)
	if err != nil {
		return nil, false, err
	}
	ct, err := encryptChaCha(msgKey, nonce, plaintext, aad)
	if err != nil {
		return nil, false, err
	}
	return &Envelope{
		Tier:           TierPostQuantum,
		Version:        1,
		Nonce:          base64.StdEncoding.EncodeToString(nonce),
		Ciphertext:     base64.StdEncoding.EncodeToString(ct),
		RatchetCounter: counter,
		PlaintextSize:  len(plaintext),
		KeyFingerprint: fmt.Sprintf("PQ-EPOCH-%d#MSG-%d", r.PQEpoch, counter),
	}, needsPQ, nil
}

// OpenWithKey decrypts a ratcheted message given its one-time message key.
func OpenWithKey(env *Envelope, msgKey, aad []byte) ([]byte, error) {
	nonce, err := base64.StdEncoding.DecodeString(env.Nonce)
	if err != nil {
		return nil, err
	}
	ct, err := base64.StdEncoding.DecodeString(env.Ciphertext)
	if err != nil {
		return nil, err
	}
	return decryptChaCha(msgKey, nonce, ct, aad)
}
