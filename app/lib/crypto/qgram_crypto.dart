import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart' as c;
import 'package:pqcrypto/pqcrypto.dart';

import '../models/models.dart';

/// Pure-Dart client-side 4-tier cryptography engine matching the Go backend spec.
/// Runs natively on iOS, Android, Web, Windows, macOS, and Linux!
class QGramCryptoEngine {
  static final _x25519 = c.X25519();
  static final _aesGcm = c.AesGcm.with256bits();
  static final _chacha = c.Chacha20.poly1305Aead();
  static final _hkdf = c.Hkdf(hmac: c.Hmac.sha256(), outputLength: 32);
  static final _hkdf64 = c.Hkdf(hmac: c.Hmac.sha256(), outputLength: 64);

  /// Power-of-two traffic-analysis padding (minimum 64 bytes) with 4-byte length prefix.
  static Uint8List padTrafficBucket(Uint8List plaintext) {
    final needed = plaintext.length + 4;
    var bucket = 64;
    while (bucket < needed) {
      bucket *= 2;
    }
    final out = Uint8List(bucket);
    final bd = ByteData.sublistView(out);
    bd.setUint32(0, plaintext.length, Endian.big);
    out.setRange(4, 4 + plaintext.length, plaintext);
    final rng = Random.secure();
    for (var i = needed; i < bucket; i++) {
      out[i] = rng.nextInt(256);
    }
    return out;
  }

  static Uint8List unpadTrafficBucket(Uint8List padded) {
    if (padded.length < 4) throw StateError('Padded payload too short');
    final len = ByteData.sublistView(padded).getUint32(0, Endian.big);
    if (4 + len > padded.length) throw StateError('Invalid padding length');
    return Uint8List.fromList(padded.sublist(4, 4 + len));
  }

  static List<int> randomBytes(int n) {
    final rng = Random.secure();
    return List<int>.generate(n, (_) => rng.nextInt(256));
  }

  /// Compute 4x4 identicon grid values [0..15] from any key/fingerprint bytes.
  static List<int> computeSafetyGrid(List<int> seed) {
    final digest = hash.sha256.convert(seed).bytes;
    return List<int>.generate(16, (i) => digest[i] & 0x0F);
  }

  /// Runs real client-side round-trip encrypt + decrypt benchmarks across all 4 tiers
  /// using pure Dart `pqcrypto` (FIPS 203 ML-KEM-768/1024) + `cryptography` (X25519/AES-GCM/ChaCha20).
  static Future<List<QBenchResult>> runLocalBenchmark(String sampleText) async {
    final pt = Uint8List.fromList(utf8.encode(sampleText.isEmpty ? 'QGram Post-Quantum Test 🔐' : sampleText));
    final aad = utf8.encode('qgram-client-bench');
    final results = <QBenchResult>[];

    // Pre-generate recipient identity keys once.
    final rxKeyPair = await _x25519.newKeyPair();
    final rxPub = await rxKeyPair.extractPublicKey();
    final (pk768, sk768) = PqcKem.kyber768.generateKeyPair();
    final (pk1024, sk1024) = PqcKem.kyber1024.generateKeyPair();
    final cloudKey = c.SecretKey(randomBytes(32));

    // Tier 1: Cloud MTProto-style AES-256-GCM
    {
      final swE = Stopwatch()..start();
      final box = await _aesGcm.encrypt(pt, secretKey: cloudKey, nonce: randomBytes(12), aad: aad);
      swE.stop();
      final swD = Stopwatch()..start();
      final dec = await _aesGcm.decrypt(box, secretKey: cloudKey, aad: aad);
      swD.stop();
      results.add(QBenchResult(
        tier: CryptoTier.cloud,
        name: 'Cloud Transport (MTProto-style)',
        encryptMicros: swE.elapsedMicroseconds,
        decryptMicros: swD.elapsedMicroseconds,
        ciphertextBytes: box.cipherText.length + box.mac.bytes.length,
        wireOverheadBytes: box.mac.bytes.length,
        paddedSize: 0,
        quantumResistant: false,
        verified: utf8.decode(dec) == utf8.decode(pt),
        source: 'Dart local (cryptography)',
      ));
    }

    // Tier 2: Secret E2EE (X25519 + HKDF + AES-256-GCM)
    {
      final swE = Stopwatch()..start();
      final eph = await _x25519.newKeyPair();
      final ephPub = await eph.extractPublicKey();
      final ss = await _x25519.sharedSecretKey(keyPair: eph, remotePublicKey: rxPub);
      final k = await _hkdf.deriveKey(secretKey: ss, nonce: ephPub.bytes, info: utf8.encode('qgram-e2ee'));
      final box = await _aesGcm.encrypt(pt, secretKey: k, nonce: randomBytes(12), aad: aad);
      swE.stop();

      final swD = Stopwatch()..start();
      final ssR = await _x25519.sharedSecretKey(keyPair: rxKeyPair, remotePublicKey: ephPub);
      final kR = await _hkdf.deriveKey(secretKey: ssR, nonce: ephPub.bytes, info: utf8.encode('qgram-e2ee'));
      final dec = await _aesGcm.decrypt(box, secretKey: kR, aad: aad);
      swD.stop();

      results.add(QBenchResult(
        tier: CryptoTier.secretE2ee,
        name: 'Secret E2EE (X25519 + AES-256-GCM)',
        encryptMicros: swE.elapsedMicroseconds,
        decryptMicros: swD.elapsedMicroseconds,
        ciphertextBytes: box.cipherText.length + box.mac.bytes.length,
        wireOverheadBytes: ephPub.bytes.length + box.mac.bytes.length,
        paddedSize: 0,
        quantumResistant: false,
        verified: utf8.decode(dec) == utf8.decode(pt),
        source: 'Dart local (X25519 + AES-GCM)',
      ));
    }

    // Tier 3: Post-Quantum Hybrid PQXDH (ML-KEM-768 + X25519 + ChaCha20-Poly1305)
    {
      final swE = Stopwatch()..start();
      final eph = await _x25519.newKeyPair();
      final ephPub = await eph.extractPublicKey();
      final xSS = await (await _x25519.sharedSecretKey(keyPair: eph, remotePublicKey: rxPub)).extractBytes();
      final (kemCT, kemSS) = PqcKem.kyber768.encapsulate(pk768);
      final k = await _hkdf.deriveKey(
        secretKey: c.SecretKey([...xSS, ...kemSS]),
        nonce: [...ephPub.bytes, ...kemCT.sublist(0, 16)],
        info: utf8.encode('qgram-pqxdh-768'),
      );
      final box = await _chacha.encrypt(pt, secretKey: k, nonce: randomBytes(12), aad: aad);
      swE.stop();

      final swD = Stopwatch()..start();
      final xSSR = await (await _x25519.sharedSecretKey(keyPair: rxKeyPair, remotePublicKey: ephPub)).extractBytes();
      final kemSSR = PqcKem.kyber768.decapsulate(sk768, kemCT);
      final kR = await _hkdf.deriveKey(
        secretKey: c.SecretKey([...xSSR, ...kemSSR]),
        nonce: [...ephPub.bytes, ...kemCT.sublist(0, 16)],
        info: utf8.encode('qgram-pqxdh-768'),
      );
      final dec = await _chacha.decrypt(box, secretKey: kR, aad: aad);
      swD.stop();

      results.add(QBenchResult(
        tier: CryptoTier.pqHybrid,
        name: 'Post-Quantum Hybrid (ML-KEM-768)',
        encryptMicros: swE.elapsedMicroseconds,
        decryptMicros: swD.elapsedMicroseconds,
        ciphertextBytes: box.cipherText.length + box.mac.bytes.length,
        wireOverheadBytes: ephPub.bytes.length + kemCT.length + box.mac.bytes.length,
        paddedSize: 0,
        quantumResistant: true,
        verified: utf8.decode(dec) == utf8.decode(pt),
        source: 'Dart local (pqcrypto ML-KEM-768)',
      ));
    }

    // Tier 4: Phantom Vault Cascade (ML-KEM-1024 + X25519 + Padding + AES-256-GCM ∘ ChaCha20-Poly1305)
    {
      final swE = Stopwatch()..start();
      final eph = await _x25519.newKeyPair();
      final ephPub = await eph.extractPublicKey();
      final xSS = await (await _x25519.sharedSecretKey(keyPair: eph, remotePublicKey: rxPub)).extractBytes();
      final (kemCT, kemSS) = PqcKem.kyber1024.encapsulate(pk1024);
      final padded = padTrafficBucket(pt);
      final km = await (await _hkdf64.deriveKey(
        secretKey: c.SecretKey([...xSS, ...kemSS]),
        nonce: [...ephPub.bytes, ...kemCT.sublist(0, 16)],
        info: utf8.encode('qgram-phantom-vault-1024'),
      ))
          .extractBytes();
      final innerBox = await _aesGcm.encrypt(padded, secretKey: c.SecretKey(km.sublist(0, 32)), nonce: randomBytes(12), aad: aad);
      final innerConcat = innerBox.concatenation(nonce: true, mac: true);
      final outerBox = await _chacha.encrypt(innerConcat, secretKey: c.SecretKey(km.sublist(32, 64)), nonce: randomBytes(12), aad: aad);
      swE.stop();

      final swD = Stopwatch()..start();
      final xSSR = await (await _x25519.sharedSecretKey(keyPair: rxKeyPair, remotePublicKey: ephPub)).extractBytes();
      final kemSSR = PqcKem.kyber1024.decapsulate(sk1024, kemCT);
      final kmR = await (await _hkdf64.deriveKey(
        secretKey: c.SecretKey([...xSSR, ...kemSSR]),
        nonce: [...ephPub.bytes, ...kemCT.sublist(0, 16)],
        info: utf8.encode('qgram-phantom-vault-1024'),
      ))
          .extractBytes();
      final innerBack = await _chacha.decrypt(outerBox, secretKey: c.SecretKey(kmR.sublist(32, 64)), aad: aad);
      final parsedInner = c.SecretBox.fromConcatenation(innerBack, nonceLength: 12, macLength: 16);
      final paddedBack = await _aesGcm.decrypt(parsedInner, secretKey: c.SecretKey(kmR.sublist(0, 32)), aad: aad);
      final unpadded = unpadTrafficBucket(Uint8List.fromList(paddedBack));
      swD.stop();

      results.add(QBenchResult(
        tier: CryptoTier.phantomVault,
        name: 'Phantom Vault (ML-KEM-1024 Cascade)',
        encryptMicros: swE.elapsedMicroseconds,
        decryptMicros: swD.elapsedMicroseconds,
        ciphertextBytes: outerBox.cipherText.length + outerBox.mac.bytes.length,
        wireOverheadBytes: ephPub.bytes.length + kemCT.length + (outerBox.cipherText.length + outerBox.mac.bytes.length - pt.length),
        paddedSize: padded.length,
        quantumResistant: true,
        verified: utf8.decode(unpadded) == utf8.decode(pt),
        source: 'Dart local (pqcrypto ML-KEM-1024)',
      ));
    }

    return results;
  }
}
