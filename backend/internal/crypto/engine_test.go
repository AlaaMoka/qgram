package crypto

import (
	"crypto/rand"
	"encoding/base64"
	"testing"
)

func TestAllFourTiersRoundTrip(t *testing.T) {
	alice, err := GenerateKeyBundle("alice")
	if err != nil {
		t.Fatalf("GenerateKeyBundle failed: %v", err)
	}
	msg := []byte("أهلاً يا أحمد! رسالة سرية مشفرة بأحدث تقنيات ما بعد الكوانتم 🚀")
	aad := []byte("chat:101|sender:bob|msg:42")

	for _, spec := range Catalog() {
		t.Run(string(spec.Tier), func(t *testing.T) {
			env, err := Encrypt(spec.Tier, msg, alice.Public, alice.CloudKey, aad)
			if err != nil {
				t.Fatalf("Encrypt(%s) failed: %v", spec.Tier, err)
			}
			dec, err := Decrypt(env, alice, alice.CloudKey)
			if err != nil {
				t.Fatalf("Decrypt(%s) failed: %v", spec.Tier, err)
			}
			if string(dec) != string(msg) {
				t.Fatalf("mismatch: got %q, want %q", dec, msg)
			}

			// Verify Phantom Vault enforces power-of-two traffic padding.
			if spec.Tier == TierPhantomVault {
				if env.PaddedSize < len(msg)+4 || (env.PaddedSize&(env.PaddedSize-1)) != 0 {
					t.Fatalf("expected power-of-two padded size >= %d, got %d", len(msg)+4, env.PaddedSize)
				}
			}

			// Verify tamper detection on ciphertext.
			rawCT, _ := base64.StdEncoding.DecodeString(env.Ciphertext)
			rawCT[0] ^= 0xFF
			env.Ciphertext = base64.StdEncoding.EncodeToString(rawCT)
			if _, err := Decrypt(env, alice, alice.CloudKey); err == nil {
				t.Fatalf("Decrypt(%s) should have failed on tampered ciphertext", spec.Tier)
			}
		})
	}
}

func TestDoubleRatchetAndPQEpoch(t *testing.T) {
	shared := make([]byte, 32)
	_, _ = rand.Read(shared)
	sender, err := NewRatchetSession("chat-7", shared, 3)
	if err != nil {
		t.Fatal(err)
	}
	receiver, err := NewRatchetSession("chat-7", shared, 3)
	if err != nil {
		t.Fatal(err)
	}
	// Align receiver's recv chain with sender's send chain for symmetric test.
	receiver.RecvChain = append([]byte{}, sender.SendChain...)

	aad := []byte("ratchet-aad")
	for i := 0; i < 4; i++ {
		env, needsPQ, err := sender.SealWithRatchet([]byte("secret message"), aad)
		if err != nil {
			t.Fatalf("msg %d seal failed: %v", i, err)
		}
		if i == 2 && !needsPQ {
			t.Fatalf("expected PQ re-encapsulation trigger at message 3")
		}
		rKey, rIdx := receiver.NextRecvKey()
		if rIdx != env.RatchetCounter {
			t.Fatalf("counter mismatch: %d != %d", rIdx, env.RatchetCounter)
		}
		pt, err := OpenWithKey(env, rKey, aad)
		if err != nil {
			t.Fatalf("msg %d open failed: %v", i, err)
		}
		if string(pt) != "secret message" {
			t.Fatalf("unexpected plaintext: %q", pt)
		}
	}

	// Simulate fresh ML-KEM re-encapsulation secret.
	kemFresh := make([]byte, 32)
	_, _ = rand.Read(kemFresh)
	if err := sender.MixPQSecret(kemFresh); err != nil {
		t.Fatal(err)
	}
	if sender.PQEpoch != 1 {
		t.Fatalf("expected PQEpoch=1, got %d", sender.PQEpoch)
	}
}
