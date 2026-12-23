import 'package:flutter/material.dart';

/// Four cryptographic security levels matching the Go backend.
enum CryptoTier {
  cloud('cloud', 'Cloud MTProto', 'سحابي', Color(0xFF38BDF8), Color(0xFF0EA5E9), Icons.cloud_done_rounded, false),
  secretE2ee('secret_e2ee', 'Secret E2EE', 'سري E2EE', Color(0xFF10B981), Color(0xFF059669), Icons.lock_rounded, false),
  pqHybrid('pq_hybrid', 'PQ ML-KEM-768', 'كوانتم 768', Color(0xFF8B5CF6), Color(0xFF06B6D4), Icons.shield_rounded, true),
  phantomVault('phantom_vault', 'Phantom Vault', 'قبو الشبح', Color(0xFFF43F5E), Color(0xFFF59E0B), Icons.layers_rounded, true);

  final String wire;
  final String shortLabel;
  final String shortLabelAr;
  final Color colorA;
  final Color colorB;
  final IconData icon;
  final bool isQuantumSafe;

  const CryptoTier(
    this.wire,
    this.shortLabel,
    this.shortLabelAr,
    this.colorA,
    this.colorB,
    this.icon,
    this.isQuantumSafe,
  );

  LinearGradient get gradient => LinearGradient(colors: [colorA, colorB]);

  String label(bool ar) => ar ? shortLabelAr : shortLabel;

  String fullName(bool ar) {
    switch (this) {
      case CryptoTier.cloud:
        return ar ? 'تشفير سحابي (أسلوب MTProto)' : 'Cloud Transport (MTProto-style)';
      case CryptoTier.secretE2ee:
        return ar ? 'محادثة سرية E2EE (X25519 + Double Ratchet)' : 'Secret E2EE (X25519 + Double Ratchet)';
      case CryptoTier.pqHybrid:
        return ar ? 'ما بعد الكوانتم الهجين (FIPS 203 ML-KEM-768 + X25519)' : 'Post-Quantum Hybrid (FIPS 203 ML-KEM-768 + X25519)';
      case CryptoTier.phantomVault:
        return ar ? 'قبو الشبح المزدوج (ML-KEM-1024 + AES ∘ ChaCha20 + Padding)' : 'Phantom Vault Cascade (ML-KEM-1024 + AES ∘ ChaCha20)';
    }
  }

  String description(bool ar) {
    switch (this) {
      case CryptoTier.cloud:
        return ar
            ? 'مزامنة سحابية سريعة لكل الأجهزة مع بحث فوري وتغليف AES-256-GCM + HMAC.'
            : 'Fast multi-device cloud sync with server search and AES-256-GCM + HMAC envelopes.';
      case CryptoTier.secretE2ee:
        return ar
            ? 'سرية أمامية لكل رسالة بمفاتيح متجددة (X25519 + HKDF Ratchet + AES-256-GCM).'
            : 'Per-message forward secrecy with X25519 ECDH and HKDF ratcheted AES-256-GCM.';
      case CryptoTier.pqHybrid:
        return ar
            ? 'حماية مقاومة للحوسبة الكمية (Harvest-Now-Decrypt-Later) عبر دمج ML-KEM-768 مع X25519 و ChaCha20-Poly1305.'
            : 'Quantum-resistant PQXDH hybrid key encapsulation combining ML-KEM-768 + X25519 with ChaCha20-Poly1305.';
      case CryptoTier.phantomVault:
        return ar
            ? 'أعلى مستوى أمان (NIST-5): تشفير مزدوج متتالي + حشو لإخفاء طول الرسائل (Power-of-Two) + تدمير بعد القراءة.'
            : 'NIST Level-5 dual-cipher cascade (AES-256-GCM ∘ ChaCha20-Poly1305) with length-hiding padding & ephemeral burn.';
    }
  }

  static CryptoTier fromWire(String? s) {
    for (final t in CryptoTier.values) {
      if (t.wire == s) return t;
    }
    return CryptoTier.cloud;
  }
}

class QUser {
  final String id;
  final String name;
  final String username;
  final String bio;
  final String avatarColor;
  final String initials;
  final bool online;
  final bool verified;
  final bool premium;
  final bool isBot;
  final String fingerprint;
  final List<int> safetyGrid;

  const QUser({
    required this.id,
    required this.name,
    required this.username,
    required this.bio,
    required this.avatarColor,
    required this.initials,
    this.online = false,
    this.verified = false,
    this.premium = false,
    this.isBot = false,
    this.fingerprint = '',
    this.safetyGrid = const [],
  });

  factory QUser.fromJson(Map<String, dynamic> j) {
    final pk = (j['public_keys'] as Map<String, dynamic>?) ?? {};
    return QUser(
      id: j['id'] ?? '',
      name: j['name'] ?? '',
      username: j['username'] ?? '',
      bio: j['bio'] ?? '',
      avatarColor: j['avatar_color'] ?? '#6366F1',
      initials: j['initials'] ?? '?',
      online: j['online'] ?? false,
      verified: j['verified'] ?? false,
      premium: j['premium'] ?? false,
      isBot: j['is_bot'] ?? false,
      fingerprint: pk['fingerprint'] ?? '',
      safetyGrid: (pk['safety_grid'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
    );
  }
}

class QReaction {
  final String emoji;
  final int count;
  final bool me;

  const QReaction({required this.emoji, required this.count, this.me = false});

  factory QReaction.fromJson(Map<String, dynamic> j) => QReaction(
        emoji: j['emoji'] ?? '👍',
        count: (j['count'] as num?)?.toInt() ?? 1,
        me: j['me'] ?? false,
      );
}

class QEnvelope {
  final CryptoTier tier;
  final String ciphertext;
  final String nonce;
  final String outerNonce;
  final String ephemeralX25519;
  final String kemCiphertext;
  final int paddedSize;
  final int plaintextSize;
  final String fingerprint;

  const QEnvelope({
    required this.tier,
    required this.ciphertext,
    required this.nonce,
    this.outerNonce = '',
    this.ephemeralX25519 = '',
    this.kemCiphertext = '',
    this.paddedSize = 0,
    this.plaintextSize = 0,
    this.fingerprint = '',
  });

  factory QEnvelope.fromJson(Map<String, dynamic> j) => QEnvelope(
        tier: CryptoTier.fromWire(j['tier']),
        ciphertext: j['ciphertext'] ?? '',
        nonce: j['nonce'] ?? '',
        outerNonce: j['outer_nonce'] ?? '',
        ephemeralX25519: j['ephemeral_x25519'] ?? '',
        kemCiphertext: j['kem_ciphertext'] ?? '',
        paddedSize: (j['padded_size'] as num?)?.toInt() ?? 0,
        plaintextSize: (j['plaintext_size'] as num?)?.toInt() ?? 0,
        fingerprint: j['key_fingerprint'] ?? '',
      );
}

class QMessage {
  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String text;
  final String type; // text, voice, video_note, system, image, file
  final int timestamp;
  final String status; // pending, sent, delivered, read
  final String replyToId;
  final String replyPreview;
  final String replySender;
  final String forwardFrom;
  final bool edited;
  final bool pinned;
  final bool silent;
  final int burnSeconds;
  final int durationSec;
  final List<int> waveform;
  final List<QReaction> reactions;
  final CryptoTier cryptoTier;
  final QEnvelope? envelope;

  const QMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.type = 'text',
    required this.timestamp,
    this.status = 'sent',
    this.replyToId = '',
    this.replyPreview = '',
    this.replySender = '',
    this.forwardFrom = '',
    this.edited = false,
    this.pinned = false,
    this.silent = false,
    this.burnSeconds = 0,
    this.durationSec = 0,
    this.waveform = const [],
    this.reactions = const [],
    this.cryptoTier = CryptoTier.cloud,
    this.envelope,
  });

  bool get isOutgoing => senderId == 'me';

  QMessage copyWith({
    String? text,
    String? status,
    bool? edited,
    bool? pinned,
    List<QReaction>? reactions,
    CryptoTier? cryptoTier,
    QEnvelope? envelope,
  }) =>
      QMessage(
        id: id,
        chatId: chatId,
        senderId: senderId,
        senderName: senderName,
        text: text ?? this.text,
        type: type,
        timestamp: timestamp,
        status: status ?? this.status,
        replyToId: replyToId,
        replyPreview: replyPreview,
        replySender: replySender,
        forwardFrom: forwardFrom,
        edited: edited ?? this.edited,
        pinned: pinned ?? this.pinned,
        silent: silent,
        burnSeconds: burnSeconds,
        durationSec: durationSec,
        waveform: waveform,
        reactions: reactions ?? this.reactions,
        cryptoTier: cryptoTier ?? this.cryptoTier,
        envelope: envelope ?? this.envelope,
      );

  factory QMessage.fromJson(Map<String, dynamic> j) => QMessage(
        id: j['id'] ?? '',
        chatId: j['chat_id'] ?? '',
        senderId: j['sender_id'] ?? '',
        senderName: j['sender_name'] ?? '',
        text: j['text'] ?? '',
        type: j['type'] ?? 'text',
        timestamp: (j['timestamp'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
        status: j['status'] ?? 'sent',
        replyToId: j['reply_to_id'] ?? '',
        replyPreview: j['reply_preview'] ?? '',
        replySender: j['reply_sender'] ?? '',
        forwardFrom: j['forward_from'] ?? '',
        edited: j['edited'] ?? false,
        pinned: j['pinned'] ?? false,
        silent: j['silent'] ?? false,
        burnSeconds: (j['burn_seconds'] as num?)?.toInt() ?? 0,
        durationSec: (j['duration_sec'] as num?)?.toInt() ?? 0,
        waveform: (j['waveform'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
        reactions: (j['reactions'] as List?)?.map((e) => QReaction.fromJson(e)).toList() ?? const [],
        cryptoTier: CryptoTier.fromWire(j['crypto_tier']),
        envelope: j['envelope'] != null ? QEnvelope.fromJson(j['envelope']) : null,
      );
}

class QChat {
  final String id;
  final String title;
  final String subtitle;
  final String kind; // direct, group, channel, bot, saved
  final String avatarColor;
  final String initials;
  final String peerUserId;
  final int memberCount;
  final bool verified;
  final bool pinned;
  final bool muted;
  final int unreadCount;
  final bool online;
  final String draft;
  final CryptoTier cryptoTier;
  final int burnSeconds;
  final String pinnedPreview;
  final List<String> folders;
  final String lastMessage;
  final int lastTime;
  final bool lastOutgoing;
  final String lastStatus;
  final String bio;
  final String username;

  const QChat({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.kind,
    required this.avatarColor,
    required this.initials,
    this.peerUserId = '',
    this.memberCount = 0,
    this.verified = false,
    this.pinned = false,
    this.muted = false,
    this.unreadCount = 0,
    this.online = false,
    this.draft = '',
    this.cryptoTier = CryptoTier.cloud,
    this.burnSeconds = 0,
    this.pinnedPreview = '',
    this.folders = const ['all'],
    this.lastMessage = '',
    this.lastTime = 0,
    this.lastOutgoing = false,
    this.lastStatus = 'read',
    this.bio = '',
    this.username = '',
  });

  QChat copyWith({
    int? unreadCount,
    bool? pinned,
    bool? muted,
    String? draft,
    CryptoTier? cryptoTier,
    int? burnSeconds,
    String? pinnedPreview,
    List<String>? folders,
    String? lastMessage,
    int? lastTime,
    bool? lastOutgoing,
    String? lastStatus,
  }) =>
      QChat(
        id: id,
        title: title,
        subtitle: subtitle,
        kind: kind,
        avatarColor: avatarColor,
        initials: initials,
        peerUserId: peerUserId,
        memberCount: memberCount,
        verified: verified,
        pinned: pinned ?? this.pinned,
        muted: muted ?? this.muted,
        unreadCount: unreadCount ?? this.unreadCount,
        online: online,
        draft: draft ?? this.draft,
        cryptoTier: cryptoTier ?? this.cryptoTier,
        burnSeconds: burnSeconds ?? this.burnSeconds,
        pinnedPreview: pinnedPreview ?? this.pinnedPreview,
        folders: folders ?? this.folders,
        lastMessage: lastMessage ?? this.lastMessage,
        lastTime: lastTime ?? this.lastTime,
        lastOutgoing: lastOutgoing ?? this.lastOutgoing,
        lastStatus: lastStatus ?? this.lastStatus,
        bio: bio,
        username: username,
      );

  factory QChat.fromJson(Map<String, dynamic> j) => QChat(
        id: j['id'] ?? '',
        title: j['title'] ?? '',
        subtitle: j['subtitle'] ?? '',
        kind: j['kind'] ?? 'direct',
        avatarColor: j['avatar_color'] ?? '#6366F1',
        initials: j['initials'] ?? '?',
        peerUserId: j['peer_user_id'] ?? '',
        memberCount: (j['member_count'] as num?)?.toInt() ?? 0,
        verified: j['verified'] ?? false,
        pinned: j['pinned'] ?? false,
        muted: j['muted'] ?? false,
        unreadCount: (j['unread_count'] as num?)?.toInt() ?? 0,
        online: j['online'] ?? false,
        draft: j['draft'] ?? '',
        cryptoTier: CryptoTier.fromWire(j['crypto_tier']),
        burnSeconds: (j['burn_seconds'] as num?)?.toInt() ?? 0,
        pinnedPreview: j['pinned_preview'] ?? '',
        folders: (j['folders'] as List?)?.map((e) => e.toString()).toList() ?? const ['all'],
        lastMessage: j['last_message'] ?? '',
        lastTime: (j['last_time'] as num?)?.toInt() ?? 0,
        lastOutgoing: j['last_outgoing'] ?? false,
        lastStatus: j['last_status'] ?? 'read',
        bio: j['bio'] ?? '',
        username: j['username'] ?? '',
      );
}

class QFolder {
  final String id;
  final String name;
  final String nameAr;
  final String icon;

  const QFolder({required this.id, required this.name, required this.nameAr, required this.icon});

  String label(bool ar) => ar ? nameAr : name;

  factory QFolder.fromJson(Map<String, dynamic> j) => QFolder(
        id: j['id'] ?? 'all',
        name: j['name'] ?? '',
        nameAr: j['name_ar'] ?? '',
        icon: j['icon'] ?? 'chat',
      );
}

class QStory {
  final String id;
  final String userId;
  final String userName;
  final String initials;
  final String color;
  final String caption;
  final bool viewed;
  final String gradientA;
  final String gradientB;

  const QStory({
    required this.id,
    required this.userId,
    required this.userName,
    required this.initials,
    required this.color,
    required this.caption,
    this.viewed = false,
    required this.gradientA,
    required this.gradientB,
  });

  QStory copyWith({bool? viewed}) => QStory(
        id: id,
        userId: userId,
        userName: userName,
        initials: initials,
        color: color,
        caption: caption,
        viewed: viewed ?? this.viewed,
        gradientA: gradientA,
        gradientB: gradientB,
      );

  factory QStory.fromJson(Map<String, dynamic> j) => QStory(
        id: j['id'] ?? '',
        userId: j['user_id'] ?? '',
        userName: j['user_name'] ?? '',
        initials: j['initials'] ?? '?',
        color: j['color'] ?? '#6366F1',
        caption: j['caption'] ?? '',
        viewed: j['viewed'] ?? false,
        gradientA: j['gradient_a'] ?? '#6366F1',
        gradientB: j['gradient_b'] ?? '#06B6D4',
      );
}

class QBenchResult {
  final CryptoTier tier;
  final String name;
  final int encryptMicros;
  final int decryptMicros;
  final int ciphertextBytes;
  final int wireOverheadBytes;
  final int paddedSize;
  final bool quantumResistant;
  final bool verified;
  final String source; // "Go 1.24 stdlib crypto/mlkem" or "Dart pure pqcrypto + cryptography"

  const QBenchResult({
    required this.tier,
    required this.name,
    required this.encryptMicros,
    required this.decryptMicros,
    required this.ciphertextBytes,
    required this.wireOverheadBytes,
    required this.paddedSize,
    required this.quantumResistant,
    required this.verified,
    required this.source,
  });

  factory QBenchResult.fromJson(Map<String, dynamic> j, String source) => QBenchResult(
        tier: CryptoTier.fromWire(j['tier']),
        name: j['name'] ?? '',
        encryptMicros: (j['encrypt_micros'] as num?)?.toInt() ?? 0,
        decryptMicros: (j['decrypt_micros'] as num?)?.toInt() ?? 0,
        ciphertextBytes: (j['ciphertext_bytes'] as num?)?.toInt() ?? 0,
        wireOverheadBytes: (j['wire_overhead_bytes'] as num?)?.toInt() ?? 0,
        paddedSize: (j['padded_size'] as num?)?.toInt() ?? 0,
        quantumResistant: j['quantum_resistant'] ?? false,
        verified: j['verified'] ?? false,
        source: source,
      );
}

class QCallState {
  final QChat chat;
  final bool isVideo;
  final bool muted;
  final bool speaker;
  final bool cameraOn;
  final int elapsedSec;
  final List<String> verificationEmojis;

  const QCallState({
    required this.chat,
    required this.isVideo,
    this.muted = false,
    this.speaker = true,
    this.cameraOn = true,
    this.elapsedSec = 0,
    this.verificationEmojis = const ['🔐', '🛡️', '⚡', '🌌'],
  });

  QCallState copyWith({bool? muted, bool? speaker, bool? cameraOn, int? elapsedSec}) => QCallState(
        chat: chat,
        isVideo: isVideo,
        muted: muted ?? this.muted,
        speaker: speaker ?? this.speaker,
        cameraOn: cameraOn ?? this.cameraOn,
        elapsedSec: elapsedSec ?? this.elapsedSec,
        verificationEmojis: verificationEmojis,
      );
}

String formatTimeShort(int epochMs) {
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
  final h = dt.hour.toString().padLeft(2, '0');
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

String formatDuration(int sec) {
  final m = (sec ~/ 60).toString();
  final s = (sec % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
