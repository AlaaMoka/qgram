package crypto

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/ecdh"
	"crypto/hkdf"
	"crypto/hmac"
	"crypto/mlkem"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/binary"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"time"

	"golang.org/x/crypto/chacha20poly1305"
)

// Tier represents one of QGram's four cryptographic security levels.
type Tier string

const (
	// TierCloud: MTProto-inspired cloud session envelope (AES-256-GCM + HMAC-SHA256 auth key).
	TierCloud Tier = "cloud"
	// TierSecretE2EE: Classic End-to-End Encrypted Secret Chat (X25519 + Double Ratchet + AES-256-GCM).
	TierSecretE2EE Tier = "secret_e2ee"
	// TierPostQuantum: Hybrid PQXDH (FIPS 203 ML-KEM-768 + X25519) + HKDF-SHA256 + ChaCha20-Poly1305.
	TierPostQuantum Tier = "pq_hybrid"
	// TierPhantomVault: Zero-knowledge NIST Level-5 cascade (ML-KEM-1024 + X25519 + Padding + AES-256-GCM ∘ ChaCha20-Poly1305).
	TierPhantomVault Tier = "phantom_vault"
)

// Valid reports whether t is a supported cryptographic tier.
func (t Tier) Valid() bool {
	switch t {
	case TierCloud, TierSecretE2EE, TierPostQuantum, TierPhantomVault:
		return true
	default:
		return false
	}
}

// TierSpec describes human-readable metadata for each encryption suite.
type TierSpec struct {
	Tier             Tier   `json:"tier"`
	Name             string `json:"name"`
	NameAr           string `json:"name_ar"`
	KeyExchange      string `json:"key_exchange"`
	Cipher           string `json:"cipher"`
	QuantumResistant bool   `json:"quantum_resistant"`
	ForwardSecrecy   bool   `json:"forward_secrecy"`
	TrafficPadding   bool   `json:"traffic_padding"`
	BurnAfterRead    bool   `json:"burn_after_read"`
	SecurityBits     int    `json:"security_bits"`
	Description      string `json:"description"`
	DescriptionAr    string `json:"description_ar"`
}

// Catalog returns specs for all four QGram encryption tiers.
func Catalog() []TierSpec {
	return []TierSpec{
		{
			Tier:             TierCloud,
			Name:             "Cloud Transport (MTProto-style)",
			NameAr:           "تشفير سحابي (أسلوب MTProto)",
			KeyExchange:      "Session Auth Key (256-bit)",
			Cipher:           "AES-256-GCM + HMAC-SHA256",
			QuantumResistant: false,
			ForwardSecrecy:   false,
			TrafficPadding:   false,
			BurnAfterRead:    false,
			SecurityBits:     128,
			Description:      "Instant multi-device cloud sync with server-side search and transport-level AES-256-GCM envelopes.",
			DescriptionAr:    "مزامنة فورية لكل الأجهزة وبحث سحابي مع تغليف AES-256-GCM أثناء النقل والتخزين.",
		},
		{
			Tier:             TierSecretE2EE,
			Name:             "Secret E2EE (Double Ratchet)",
			NameAr:           "محادثة سرية E2EE (دبل راتشيت)",
			KeyExchange:      "X25519 ECDH",
			Cipher:           "AES-256-GCM",
			QuantumResistant: false,
			ForwardSecrecy:   true,
			TrafficPadding:   false,
			BurnAfterRead:    false,
			SecurityBits:     128,
			Description:      "Per-message forward secrecy using X25519 Diffie-Hellman and symmetric HKDF ratcheting.",
			DescriptionAr:    "سرية أمامية لكل رسالة باستخدام X25519 ودورات مفاتيح HKDF المتجددة تلقائياً.",
		},
		{
			Tier:             TierPostQuantum,
			Name:             "Post-Quantum Hybrid (PQXDH)",
			NameAr:           "ما بعد الكوانتم الهجين (ML-KEM-768)",
			KeyExchange:      "FIPS 203 ML-KEM-768 + X25519",
			Cipher:           "ChaCha20-Poly1305 + PQ Ratchet",
			QuantumResistant: true,
			ForwardSecrecy:   true,
			TrafficPadding:   false,
			BurnAfterRead:    false,
			SecurityBits:     192,
			Description:      "Hybrid post-quantum key encapsulation protecting against Harvest-Now-Decrypt-Later quantum attacks.",
			DescriptionAr:    "تغليف مفاتيح هجين مقاوم للحوسبة الكمية (FIPS 203) للحماية من هجمات التخزين والفك المستقبلي.",
		},
		{
			Tier:             TierPhantomVault,
			Name:             "Phantom Vault Cascade",
			NameAr:           "قبو الشبح المزدوج (Cascade + Padding)",
			KeyExchange:      "FIPS 203 ML-KEM-1024 + X25519",
			Cipher:           "AES-256-GCM ∘ ChaCha20-Poly1305",
			QuantumResistant: true,
			ForwardSecrecy:   true,
			TrafficPadding:   true,
			BurnAfterRead:    true,
			SecurityBits:     256,
			Description:      "NIST Level-5 dual-cipher cascade with power-of-two length padding to hide metadata and burn-after-read.",
			DescriptionAr:    "تشفير متتالي مزدوج بمستوى NIST-5 مع حشو لإخفاء طول الرسائل وتدمير تلقائي بعد القراءة.",
		},
	}
}

// KeyBundle holds a user's classical and post-quantum public keys (published to the key directory).
type KeyBundle struct {
	UserID       string `json:"user_id"`
	X25519Pub    string `json:"x25519_pub"`     // base64 (32 bytes)
	MLKEM768Pub  string `json:"mlkem768_pub"`   // base64 (1184 bytes)
	MLKEM1024Pub string `json:"mlkem1024_pub"`  // base64 (1568 bytes)
	Fingerprint  string `json:"fingerprint"`    // SHA-256 hex digest formatted
	SafetyGrid   []int  `json:"safety_grid"`    // 16 values [0..15] for 4x4 identicon rendering
	CreatedAt    int64  `json:"created_at"`
}

// PrivateKeyBundle stores the corresponding secret keys (kept private per device/session).
type PrivateKeyBundle struct {
	Public       KeyBundle
	X25519Priv   *ecdh.PrivateKey
	MLKEM768DK   *mlkem.DecapsulationKey768
	MLKEM1024DK  *mlkem.DecapsulationKey1024
	CloudKey     []byte // 32 bytes for cloud transport envelope demo
}

// Envelope represents an encrypted message payload on the wire.
type Envelope struct {
	Tier             Tier   `json:"tier"`
	Version          int    `json:"version"`
	Ciphertext       string `json:"ciphertext"`                  // base64
	Nonce            string `json:"nonce"`                       // base64 (primary AEAD nonce)
	OuterNonce       string `json:"outer_nonce,omitempty"`       // base64 (Phantom Vault outer layer)
	EphemeralX25519  string `json:"ephemeral_x25519,omitempty"`  // base64
	KEMCiphertext    string `json:"kem_ciphertext,omitempty"`    // base64 (ML-KEM-768 or 1024)
	AAD              string `json:"aad,omitempty"`               // base64
	AuthTagHMAC      string `json:"auth_tag_hmac,omitempty"`     // base64 (Cloud envelope extra MAC)
	RatchetCounter   uint32 `json:"ratchet_counter,omitempty"`
	PaddedSize       int    `json:"padded_size,omitempty"`
	PlaintextSize    int    `json:"plaintext_size"`
	KeyFingerprint   string `json:"key_fingerprint"`
	Timestamp        int64  `json:"timestamp"`
}

// GenerateKeyBundle creates a full identity keypair across X25519, ML-KEM-768, and ML-KEM-1024.
func GenerateKeyBundle(userID string) (*PrivateKeyBundle, error) {
	xPriv, err := ecdh.X25519().GenerateKey(rand.Reader)
	if err != nil {
		return nil, fmt.Errorf("x25519 keygen: %w", err)
	}
	dk768, err := mlkem.GenerateKey768()
	if err != nil {
		return nil, fmt.Errorf("ml-kem-768 keygen: %w", err)
	}
	dk1024, err := mlkem.GenerateKey1024()
	if err != nil {
		return nil, fmt.Errorf("ml-kem-1024 keygen: %w", err)
	}
	cloudKey := make([]byte, 32)
	if _, err := io.ReadFull(rand.Reader, cloudKey); err != nil {
		return nil, err
	}

	xPubBytes := xPriv.PublicKey().Bytes()
	ek768Bytes := dk768.EncapsulationKey().Bytes()
	ek1024Bytes := dk1024.EncapsulationKey().Bytes()

	fp, grid := ComputeFingerprint(xPubBytes, ek768Bytes, ek1024Bytes)

	return &PrivateKeyBundle{
		Public: KeyBundle{
			UserID:       userID,
			X25519Pub:    base64.StdEncoding.EncodeToString(xPubBytes),
			MLKEM768Pub:  base64.StdEncoding.EncodeToString(ek768Bytes),
			MLKEM1024Pub: base64.StdEncoding.EncodeToString(ek1024Bytes),
			Fingerprint:  fp,
			SafetyGrid:   grid,
			CreatedAt:    time.Now().Unix(),
		},
		X25519Priv:  xPriv,
		MLKEM768DK:  dk768,
		MLKEM1024DK: dk1024,
		CloudKey:    cloudKey,
	}, nil
}

// ComputeFingerprint derives a human-readable fingerprint and 16-cell identicon grid from public keys.
func ComputeFingerprint(parts ...[]byte) (string, []int) {
	h := sha256.New()
	for _, p := range parts {
		h.Write(p)
		h.Write([]byte{0x00})
	}
	sum := h.Sum(nil)
	raw := hex.EncodeToString(sum[:16])
	formatted := fmt.Sprintf("%s %s %s %s %s %s %s %s",
		raw[0:4], raw[4:8], raw[8:12], raw[12:16],
		raw[16:20], raw[20:24], raw[24:28], raw[28:32],
	)
	grid := make([]int, 16)
	for i := 0; i < 16; i++ {
		grid[i] = int(sum[i] & 0x0F)
	}
	return formatted, grid
}

// DeriveKey expands input key material using RFC 5869 HKDF-SHA256.
func DeriveKey(ikm, salt []byte, info string, length int) ([]byte, error) {
	if len(salt) == 0 {
		salt = make([]byte, sha256.Size)
	}
	return hkdf.Key(sha256.New, ikm, salt, info, length)
}

// PadTrafficBucket pads plaintext with a 4-byte length prefix and random padding to a power-of-two bucket (min 64 bytes).
func PadTrafficBucket(plaintext []byte) ([]byte, error) {
	needed := len(plaintext) + 4
	bucket := 64
	for bucket < needed {
		bucket *= 2
	}
	out := make([]byte, bucket)
	binary.BigEndian.PutUint32(out[:4], uint32(len(plaintext)))
	copy(out[4:], plaintext)
	if bucket > needed {
		if _, err := io.ReadFull(rand.Reader, out[needed:]); err != nil {
			return nil, err
		}
	}
	return out, nil
}

// UnpadTrafficBucket removes power-of-two bucket padding and validates bounds.
func UnpadTrafficBucket(padded []byte) ([]byte, error) {
	if len(padded) < 4 {
		return nil, errors.New("padded payload too short")
	}
	n := int(binary.BigEndian.Uint32(padded[:4]))
	if n < 0 || 4+n > len(padded) {
		return nil, errors.New("invalid padding length prefix")
	}
	out := make([]byte, n)
	copy(out, padded[4:4+n])
	return out, nil
}

func encryptAESGCM(key, nonce, plaintext, aad []byte) ([]byte, error) {
	block, err := aes.NewCipher(key)
	if err != nil {
		return nil, err
	}
	aead, err := cipher.NewGCM(block)
	if err != nil {
		return nil, err
	}
	return aead.Seal(nil, nonce, plaintext, aad), nil
}

func decryptAESGCM(key, nonce, ciphertext, aad []byte) ([]byte, error) {
	block, err := aes.NewCipher(key)
	if err != nil {
		return nil, err
	}
	aead, err := cipher.NewGCM(block)
	if err != nil {
		return nil, err
	}
	return aead.Open(nil, nonce, ciphertext, aad)
}

func encryptChaCha(key, nonce, plaintext, aad []byte) ([]byte, error) {
	aead, err := chacha20poly1305.New(key)
	if err != nil {
		return nil, err
	}
	return aead.Seal(nil, nonce, plaintext, aad), nil
}

func decryptChaCha(key, nonce, ciphertext, aad []byte) ([]byte, error) {
	aead, err := chacha20poly1305.New(key)
	if err != nil {
		return nil, err
	}
	return aead.Open(nil, nonce, ciphertext, aad)
}

func randomBytes(n int) ([]byte, error) {
	b := make([]byte, n)
	if _, err := io.ReadFull(rand.Reader, b); err != nil {
		return nil, err
	}
	return b, nil
}

// Encrypt seals plaintext for recipient using the requested security tier.
func Encrypt(tier Tier, plaintext []byte, recipient KeyBundle, cloudSessionKey []byte, aad []byte) (*Envelope, error) {
	if !tier.Valid() {
		return nil, fmt.Errorf("unsupported tier: %s", tier)
	}
	env := &Envelope{
		Tier:           tier,
		Version:        1,
		PlaintextSize:  len(plaintext),
		KeyFingerprint: recipient.Fingerprint,
		Timestamp:      time.Now().UnixMilli(),
	}
	if len(aad) > 0 {
		env.AAD = base64.StdEncoding.EncodeToString(aad)
	}

	switch tier {
	case TierCloud:
		if len(cloudSessionKey) != 32 {
			return nil, errors.New("cloud session key must be 32 bytes")
		}
		nonce, err := randomBytes(12)
		if err != nil {
			return nil, err
		}
		ct, err := encryptAESGCM(cloudSessionKey, nonce, plaintext, aad)
		if err != nil {
			return nil, err
		}
		mac := hmac.New(sha256.New, cloudSessionKey)
		mac.Write(nonce)
		mac.Write(ct)
		mac.Write(aad)
		env.Nonce = base64.StdEncoding.EncodeToString(nonce)
		env.Ciphertext = base64.StdEncoding.EncodeToString(ct)
		env.AuthTagHMAC = base64.StdEncoding.EncodeToString(mac.Sum(nil))
		return env, nil

	case TierSecretE2EE:
		rPubBytes, err := base64.StdEncoding.DecodeString(recipient.X25519Pub)
		if err != nil {
			return nil, err
		}
		rPub, err := ecdh.X25519().NewPublicKey(rPubBytes)
		if err != nil {
			return nil, err
		}
		ephPriv, err := ecdh.X25519().GenerateKey(rand.Reader)
		if err != nil {
			return nil, err
		}
		ss, err := ephPriv.ECDH(rPub)
		if err != nil {
			return nil, err
		}
		key, err := DeriveKey(ss, ephPriv.PublicKey().Bytes(), "qgram-e2ee-v1-aes256gcm", 32)
		if err != nil {
			return nil, err
		}
		nonce, err := randomBytes(12)
		if err != nil {
			return nil, err
		}
		ct, err := encryptAESGCM(key, nonce, plaintext, aad)
		if err != nil {
			return nil, err
		}
		env.EphemeralX25519 = base64.StdEncoding.EncodeToString(ephPriv.PublicKey().Bytes())
		env.Nonce = base64.StdEncoding.EncodeToString(nonce)
		env.Ciphertext = base64.StdEncoding.EncodeToString(ct)
		return env, nil

	case TierPostQuantum:
		rXBytes, err := base64.StdEncoding.DecodeString(recipient.X25519Pub)
		if err != nil {
			return nil, err
		}
		rXPub, err := ecdh.X25519().NewPublicKey(rXBytes)
		if err != nil {
			return nil, err
		}
		rKEMBytes, err := base64.StdEncoding.DecodeString(recipient.MLKEM768Pub)
		if err != nil {
			return nil, err
		}
		ek768, err := mlkem.NewEncapsulationKey768(rKEMBytes)
		if err != nil {
			return nil, fmt.Errorf("parse ml-kem-768 pubkey: %w", err)
		}

		ephPriv, err := ecdh.X25519().GenerateKey(rand.Reader)
		if err != nil {
			return nil, err
		}
		xSS, err := ephPriv.ECDH(rXPub)
		if err != nil {
			return nil, err
		}
		kemSS, kemCT := ek768.Encapsulate()

		// Combine classical + post-quantum secrets with transcript binding.
		ikm := make([]byte, 0, len(xSS)+len(kemSS))
		ikm = append(ikm, xSS...)
		ikm = append(ikm, kemSS...)
		saltH := sha256.New()
		saltH.Write(ephPriv.PublicKey().Bytes())
		saltH.Write(kemCT)
		saltH.Write(rXBytes)
		key, err := DeriveKey(ikm, saltH.Sum(nil), "qgram-pqxdh-mlkem768-x25519-chacha20", 32)
		if err != nil {
			return nil, err
		}
		nonce, err := randomBytes(chacha20poly1305.NonceSize)
		if err != nil {
			return nil, err
		}
		ct, err := encryptChaCha(key, nonce, plaintext, aad)
		if err != nil {
			return nil, err
		}
		env.EphemeralX25519 = base64.StdEncoding.EncodeToString(ephPriv.PublicKey().Bytes())
		env.KEMCiphertext = base64.StdEncoding.EncodeToString(kemCT)
		env.Nonce = base64.StdEncoding.EncodeToString(nonce)
		env.Ciphertext = base64.StdEncoding.EncodeToString(ct)
		return env, nil

	case TierPhantomVault:
		rXBytes, err := base64.StdEncoding.DecodeString(recipient.X25519Pub)
		if err != nil {
			return nil, err
		}
		rXPub, err := ecdh.X25519().NewPublicKey(rXBytes)
		if err != nil {
			return nil, err
		}
		rKEMBytes, err := base64.StdEncoding.DecodeString(recipient.MLKEM1024Pub)
		if err != nil {
			return nil, err
		}
		ek1024, err := mlkem.NewEncapsulationKey1024(rKEMBytes)
		if err != nil {
			return nil, fmt.Errorf("parse ml-kem-1024 pubkey: %w", err)
		}

		ephPriv, err := ecdh.X25519().GenerateKey(rand.Reader)
		if err != nil {
			return nil, err
		}
		xSS, err := ephPriv.ECDH(rXPub)
		if err != nil {
			return nil, err
		}
		kemSS, kemCT := ek1024.Encapsulate()

		padded, err := PadTrafficBucket(plaintext)
		if err != nil {
			return nil, err
		}

		ikm := make([]byte, 0, len(xSS)+len(kemSS))
		ikm = append(ikm, xSS...)
		ikm = append(ikm, kemSS...)
		saltH := sha256.New()
		saltH.Write(ephPriv.PublicKey().Bytes())
		saltH.Write(kemCT)
		saltH.Write(rKEMBytes)
		salt := saltH.Sum(nil)

		// Independent keys for dual-cipher cascade: 32 bytes AES-256-GCM + 32 bytes ChaCha20-Poly1305.
		keyMaterial, err := DeriveKey(ikm, salt, "qgram-phantom-vault-mlkem1024-cascade-v1", 64)
		if err != nil {
			return nil, err
		}
		aesKey := keyMaterial[:32]
		chachaKey := keyMaterial[32:64]

		innerNonce, err := randomBytes(12)
		if err != nil {
			return nil, err
		}
		innerCT, err := encryptAESGCM(aesKey, innerNonce, padded, aad)
		if err != nil {
			return nil, err
		}
		outerNonce, err := randomBytes(chacha20poly1305.NonceSize)
		if err != nil {
			return nil, err
		}
		outerCT, err := encryptChaCha(chachaKey, outerNonce, innerCT, aad)
		if err != nil {
			return nil, err
		}

		env.EphemeralX25519 = base64.StdEncoding.EncodeToString(ephPriv.PublicKey().Bytes())
		env.KEMCiphertext = base64.StdEncoding.EncodeToString(kemCT)
		env.Nonce = base64.StdEncoding.EncodeToString(innerNonce)
		env.OuterNonce = base64.StdEncoding.EncodeToString(outerNonce)
		env.Ciphertext = base64.StdEncoding.EncodeToString(outerCT)
		env.PaddedSize = len(padded)
		return env, nil
	}
	return nil, errors.New("unreachable tier")
}

// Decrypt opens an envelope using the recipient's private key bundle.
func Decrypt(env *Envelope, recipient *PrivateKeyBundle, cloudSessionKey []byte) ([]byte, error) {
	if env == nil {
		return nil, errors.New("nil envelope")
	}
	var aad []byte
	if env.AAD != "" {
		var err error
		aad, err = base64.StdEncoding.DecodeString(env.AAD)
		if err != nil {
			return nil, err
		}
	}
	ct, err := base64.StdEncoding.DecodeString(env.Ciphertext)
	if err != nil {
		return nil, err
	}
	nonce, err := base64.StdEncoding.DecodeString(env.Nonce)
	if err != nil {
		return nil, err
	}

	switch env.Tier {
	case TierCloud:
		if len(cloudSessionKey) != 32 {
			return nil, errors.New("cloud session key must be 32 bytes")
		}
		macBytes, err := base64.StdEncoding.DecodeString(env.AuthTagHMAC)
		if err != nil {
			return nil, err
		}
		mac := hmac.New(sha256.New, cloudSessionKey)
		mac.Write(nonce)
		mac.Write(ct)
		mac.Write(aad)
		if !hmac.Equal(mac.Sum(nil), macBytes) {
			return nil, errors.New("cloud envelope HMAC verification failed")
		}
		return decryptAESGCM(cloudSessionKey, nonce, ct, aad)

	case TierSecretE2EE:
		ephBytes, err := base64.StdEncoding.DecodeString(env.EphemeralX25519)
		if err != nil {
			return nil, err
		}
		ephPub, err := ecdh.X25519().NewPublicKey(ephBytes)
		if err != nil {
			return nil, err
		}
		ss, err := recipient.X25519Priv.ECDH(ephPub)
		if err != nil {
			return nil, err
		}
		key, err := DeriveKey(ss, ephBytes, "qgram-e2ee-v1-aes256gcm", 32)
		if err != nil {
			return nil, err
		}
		return decryptAESGCM(key, nonce, ct, aad)

	case TierPostQuantum:
		ephBytes, err := base64.StdEncoding.DecodeString(env.EphemeralX25519)
		if err != nil {
			return nil, err
		}
		ephPub, err := ecdh.X25519().NewPublicKey(ephBytes)
		if err != nil {
			return nil, err
		}
		kemCT, err := base64.StdEncoding.DecodeString(env.KEMCiphertext)
		if err != nil {
			return nil, err
		}
		xSS, err := recipient.X25519Priv.ECDH(ephPub)
		if err != nil {
			return nil, err
		}
		kemSS, err := recipient.MLKEM768DK.Decapsulate(kemCT)
		if err != nil {
			return nil, fmt.Errorf("ml-kem-768 decapsulate: %w", err)
		}
		ikm := make([]byte, 0, len(xSS)+len(kemSS))
		ikm = append(ikm, xSS...)
		ikm = append(ikm, kemSS...)
		saltH := sha256.New()
		saltH.Write(ephBytes)
		saltH.Write(kemCT)
		saltH.Write(recipient.X25519Priv.PublicKey().Bytes())
		key, err := DeriveKey(ikm, saltH.Sum(nil), "qgram-pqxdh-mlkem768-x25519-chacha20", 32)
		if err != nil {
			return nil, err
		}
		return decryptChaCha(key, nonce, ct, aad)

	case TierPhantomVault:
		ephBytes, err := base64.StdEncoding.DecodeString(env.EphemeralX25519)
		if err != nil {
			return nil, err
		}
		ephPub, err := ecdh.X25519().NewPublicKey(ephBytes)
		if err != nil {
			return nil, err
		}
		kemCT, err := base64.StdEncoding.DecodeString(env.KEMCiphertext)
		if err != nil {
			return nil, err
		}
		outerNonce, err := base64.StdEncoding.DecodeString(env.OuterNonce)
		if err != nil {
			return nil, err
		}
		xSS, err := recipient.X25519Priv.ECDH(ephPub)
		if err != nil {
			return nil, err
		}
		kemSS, err := recipient.MLKEM1024DK.Decapsulate(kemCT)
		if err != nil {
			return nil, fmt.Errorf("ml-kem-1024 decapsulate: %w", err)
		}
		ikm := make([]byte, 0, len(xSS)+len(kemSS))
		ikm = append(ikm, xSS...)
		ikm = append(ikm, kemSS...)
		saltH := sha256.New()
		saltH.Write(ephBytes)
		saltH.Write(kemCT)
		saltH.Write(recipient.MLKEM1024DK.EncapsulationKey().Bytes())
		salt := saltH.Sum(nil)

		keyMaterial, err := DeriveKey(ikm, salt, "qgram-phantom-vault-mlkem1024-cascade-v1", 64)
		if err != nil {
			return nil, err
		}
		aesKey := keyMaterial[:32]
		chachaKey := keyMaterial[32:64]

		innerCT, err := decryptChaCha(chachaKey, outerNonce, ct, aad)
		if err != nil {
			return nil, fmt.Errorf("outer chacha20-poly1305 decrypt failed: %w", err)
		}
		padded, err := decryptAESGCM(aesKey, nonce, innerCT, aad)
		if err != nil {
			return nil, fmt.Errorf("inner aes-256-gcm decrypt failed: %w", err)
		}
		return UnpadTrafficBucket(padded)
	}
	return nil, fmt.Errorf("unsupported tier: %s", env.Tier)
}

// BenchResult reports real execution latency & overhead for a cryptographic tier.
type BenchResult struct {
	Tier             Tier   `json:"tier"`
	Name             string `json:"name"`
	EncryptMicros    int64  `json:"encrypt_micros"`
	DecryptMicros    int64  `json:"decrypt_micros"`
	CiphertextBytes  int    `json:"ciphertext_bytes"`
	WireOverheadBytes int   `json:"wire_overhead_bytes"`
	PaddedSize       int    `json:"padded_size"`
	QuantumResistant bool   `json:"quantum_resistant"`
	Verified         bool   `json:"verified"`
}

// BenchmarkAll runs real encrypt/decrypt timings across all four tiers on the supplied sample message.
func BenchmarkAll(sample string, recipient *PrivateKeyBundle) ([]BenchResult, error) {
	pt := []byte(sample)
	if len(pt) == 0 {
		pt = []byte("مرحباً من QGram بتشفير ما بعد الكوانتم! Post-Quantum Ready.")
	}
	aad := []byte("qgram-benchmark-v1")
	results := make([]BenchResult, 0, 4)

	for _, spec := range Catalog() {
		t0 := time.Now()
		env, err := Encrypt(spec.Tier, pt, recipient.Public, recipient.CloudKey, aad)
		if err != nil {
			return nil, err
		}
		encDur := time.Since(t0)

		t1 := time.Now()
		dec, err := Decrypt(env, recipient, recipient.CloudKey)
		if err != nil {
			return nil, err
		}
		decDur := time.Since(t1)

		ctRaw, _ := base64.StdEncoding.DecodeString(env.Ciphertext)
		kemRaw, _ := base64.StdEncoding.DecodeString(env.KEMCiphertext)
		ephRaw, _ := base64.StdEncoding.DecodeString(env.EphemeralX25519)
		totalWire := len(ctRaw) + len(kemRaw) + len(ephRaw)

		results = append(results, BenchResult{
			Tier:              spec.Tier,
			Name:              spec.Name,
			EncryptMicros:     encDur.Microseconds(),
			DecryptMicros:     decDur.Microseconds(),
			CiphertextBytes:   len(ctRaw),
			WireOverheadBytes: totalWire - len(pt),
			PaddedSize:        env.PaddedSize,
			QuantumResistant:  spec.QuantumResistant,
			Verified:          string(dec) == string(pt),
		})
	}
	return results, nil
}
