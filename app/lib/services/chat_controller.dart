import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../crypto/qgram_crypto.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'demo_seed.dart';

/// Central state controller for QGram.
/// Connects live to the Go 1.24 backend (REST + WebSocket + PTS/SEQ sync)
/// and gracefully degrades to full local mode with real pure-Dart PQ crypto if offline.
class ChatController extends ChangeNotifier {
  static const String apiBase = 'http://localhost:8080';
  static const String wsUrl = 'ws://localhost:8080/ws?user_id=me';

  bool isArabic = true;
  QGramThemeId themeId = QGramThemeId.obsidianAurora;
  bool animatedWallpaper = true;
  bool showInfoDrawer = false;
  bool backendOnline = false;
  int pts = 0;
  int seq = 0;

  String activeFolder = 'all';
  String searchQuery = '';
  String? selectedChatId;
  QMessage? replyingTo;
  QMessage? editingMsg;
  bool silentSend = false;
  QCallState? activeCall;
  Timer? _callTimer;
  WebSocketChannel? _ws;
  StreamSubscription? _wsSub;

  List<QFolder> folders = DemoSeed.folders();
  Map<String, QUser> users = DemoSeed.users();
  List<QStory> stories = DemoSeed.stories();
  List<QChat> chats = [];
  Map<String, List<QMessage>> messagesByChat = {};
  List<QBenchResult> serverBench = [];
  List<QBenchResult> localBench = [];
  bool benchmarking = false;

  QGramPalette get palette => QGramPalette.byId(themeId);

  QChat? get selectedChat {
    if (selectedChatId == null) return null;
    try {
      return chats.firstWhere((c) => c.id == selectedChatId);
    } catch (_) {
      return null;
    }
  }

  List<QChat> get filteredChats {
    final q = searchQuery.trim().toLowerCase();
    final list = chats.where((c) {
      if (activeFolder != 'all' && !c.folders.contains(activeFolder)) return false;
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.lastMessage.toLowerCase().contains(q) ||
          c.username.toLowerCase().contains(q);
    }).toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.lastTime.compareTo(a.lastTime);
    });
    return list;
  }

  List<QMessage> get activeMessages =>
      selectedChatId == null ? const [] : (messagesByChat[selectedChatId] ?? const []);

  int unreadForFolder(String folderId) {
    var total = 0;
    for (final c in chats) {
      if (folderId == 'all' || c.folders.contains(folderId)) {
        total += c.unreadCount;
      }
    }
    return total;
  }

  QUser? userForChat(QChat chat) => users[chat.peerUserId] ?? users['me'];

  Future<void> init({bool selectFirstOnWide = true}) async {
    final (seedChats, seedMsgs) = DemoSeed.chatsAndMessages();
    chats = seedChats;
    messagesByChat = seedMsgs;
    if (selectFirstOnWide && chats.isNotEmpty) {
      selectedChatId = chats.first.id;
    }
    notifyListeners();

    await _tryConnectBackend();
  }

  Future<void> _tryConnectBackend() async {
    try {
      final resp = await http
          .get(Uri.parse('$apiBase/api/bootstrap'))
          .timeout(const Duration(seconds: 2));
      if (resp.statusCode != 200) return;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      backendOnline = true;
      pts = (data['pts'] as num?)?.toInt() ?? 0;
      seq = (data['seq'] as num?)?.toInt() ?? 0;

      if (data['folders'] is List) {
        folders = (data['folders'] as List).map((e) => QFolder.fromJson(e)).toList();
      }
      if (data['users'] is Map<String, dynamic>) {
        users = (data['users'] as Map<String, dynamic>).map((k, v) => MapEntry(k, QUser.fromJson(v)));
      }
      if (data['stories'] is List) {
        stories = (data['stories'] as List).map((e) => QStory.fromJson(e)).toList();
      }
      if (data['chats'] is List) {
        chats = (data['chats'] as List).map((e) => QChat.fromJson(e)).toList();
      }
      if (selectedChatId != null) {
        await loadMessages(selectedChatId!);
      }
      _connectWebSocket();
      notifyListeners();
    } catch (_) {
      backendOnline = false;
      notifyListeners();
    }
  }

  void _connectWebSocket() {
    try {
      _wsSub?.cancel();
      _ws?.sink.close();
      _ws = WebSocketChannel.connect(Uri.parse(wsUrl));
      _wsSub = _ws!.stream.listen(
        (raw) {
          try {
            final ev = jsonDecode(raw as String) as Map<String, dynamic>;
            final type = ev['type'] as String?;
            final newPts = (ev['pts'] as num?)?.toInt();
            if (newPts != null && newPts > pts) pts = newPts;
            if (ev['seq'] != null) seq = (ev['seq'] as num).toInt();

            final chatId = ev['chat_id'] as String?;
            if (type == 'new_message' && chatId != null && ev['payload'] is Map<String, dynamic>) {
              final msg = QMessage.fromJson(ev['payload']);
              final list = List<QMessage>.from(messagesByChat[chatId] ?? []);
              if (!list.any((m) => m.id == msg.id)) {
                list.add(msg);
                messagesByChat[chatId] = list;
                _updateChatPreview(chatId, msg);
              }
              notifyListeners();
            } else if ((type == 'reaction' || type == 'edit_message') && chatId != null && ev['payload'] is Map<String, dynamic>) {
              final updated = QMessage.fromJson(ev['payload']);
              _replaceMessage(chatId, updated);
              notifyListeners();
            } else if (type == 'delete_message' && chatId != null && ev['payload'] is Map<String, dynamic>) {
              final id = ev['payload']['message_id'] as String?;
              if (id != null) {
                messagesByChat[chatId] = (messagesByChat[chatId] ?? []).where((m) => m.id != id).toList();
                notifyListeners();
              }
            }
          } catch (_) {}
        },
        onError: (_) {
          backendOnline = false;
          notifyListeners();
        },
      );
    } catch (_) {}
  }

  Future<void> loadMessages(String chatId) async {
    if (!backendOnline) return;
    try {
      final resp = await http
          .get(Uri.parse('$apiBase/api/chats/$chatId/messages'))
          .timeout(const Duration(seconds: 2));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final list = (data['messages'] as List).map((e) => QMessage.fromJson(e)).toList();
        messagesByChat[chatId] = list;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> selectChat(String chatId) async {
    selectedChatId = chatId;
    replyingTo = null;
    editingMsg = null;
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx >= 0 && chats[idx].unreadCount > 0) {
      chats[idx] = chats[idx].copyWith(unreadCount: 0);
    }
    notifyListeners();
    await loadMessages(chatId);
    if (backendOnline) {
      unawaited(http.post(Uri.parse('$apiBase/api/chats/$chatId/read')).catchError((_) => http.Response('', 500)));
    }
  }

  void setFolder(String folderId) {
    activeFolder = folderId;
    notifyListeners();
  }

  void setSearch(String q) {
    searchQuery = q;
    notifyListeners();
  }

  void toggleLanguage() {
    isArabic = !isArabic;
    notifyListeners();
  }

  void setTheme(QGramThemeId id) {
    themeId = id;
    notifyListeners();
  }

  void toggleWallpaper() {
    animatedWallpaper = !animatedWallpaper;
    notifyListeners();
  }

  void toggleInfoDrawer() {
    showInfoDrawer = !showInfoDrawer;
    notifyListeners();
  }

  void toggleSilentSend() {
    silentSend = !silentSend;
    notifyListeners();
  }

  void startReply(QMessage msg) {
    editingMsg = null;
    replyingTo = msg;
    notifyListeners();
  }

  void startEdit(QMessage msg) {
    replyingTo = null;
    editingMsg = msg;
    notifyListeners();
  }

  void clearComposerState() {
    replyingTo = null;
    editingMsg = null;
    notifyListeners();
  }

  void markStoryViewed(String storyId) {
    stories = stories.map((s) => s.id == storyId ? s.copyWith(viewed: true) : s).toList();
    notifyListeners();
  }

  void _updateChatPreview(String chatId, QMessage msg) {
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx < 0) return;
    chats[idx] = chats[idx].copyWith(
      lastMessage: msg.type == 'voice' ? '🎤 ${msg.text}' : msg.text,
      lastTime: msg.timestamp,
      lastOutgoing: msg.isOutgoing,
      lastStatus: msg.status,
      unreadCount: (chatId != selectedChatId && !msg.isOutgoing) ? chats[idx].unreadCount + 1 : chats[idx].unreadCount,
    );
  }

  void _replaceMessage(String chatId, QMessage updated) {
    final list = List<QMessage>.from(messagesByChat[chatId] ?? []);
    final idx = list.indexWhere((m) => m.id == updated.id);
    if (idx >= 0) {
      list[idx] = updated;
      messagesByChat[chatId] = list;
    }
  }

  Future<void> sendMessage(
    String text, {
    String type = 'text',
    int durationSec = 0,
    List<int> waveform = const [],
  }) async {
    final chat = selectedChat;
    final clean = text.trim();
    if (chat == null || (clean.isEmpty && type == 'text')) return;

    // Handle Edit flow.
    if (editingMsg != null && type == 'text') {
      final target = editingMsg!;
      editingMsg = null;
      _replaceMessage(chat.id, target.copyWith(text: clean, edited: true));
      notifyListeners();
      if (backendOnline) {
        unawaited(http.patch(
          Uri.parse('$apiBase/api/chats/${chat.id}/messages/${target.id}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'text': clean}),
        ));
      }
      return;
    }

    final reply = replyingTo;
    replyingTo = null;

    final tempId = 'm_${DateTime.now().microsecondsSinceEpoch}';
    final msg = QMessage(
      id: tempId,
      chatId: chat.id,
      senderId: 'me',
      senderName: 'أنت',
      text: clean.isEmpty ? (type == 'voice' ? 'رسالة صوتية مشفرة' : 'رسالة فيديو دائرية') : clean,
      type: type,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      status: backendOnline ? 'pending' : 'read',
      replyToId: reply?.id ?? '',
      replyPreview: reply?.text ?? '',
      replySender: reply?.senderName ?? '',
      silent: silentSend,
      burnSeconds: chat.burnSeconds,
      durationSec: durationSec,
      waveform: waveform,
      cryptoTier: chat.cryptoTier,
    );

    messagesByChat[chat.id] = [...(messagesByChat[chat.id] ?? []), msg];
    _updateChatPreview(chat.id, msg);
    notifyListeners();

    if (backendOnline) {
      try {
        final resp = await http.post(
          Uri.parse('$apiBase/api/chats/${chat.id}/messages'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'text': msg.text,
            'type': msg.type,
            'reply_to_id': msg.replyToId,
            'reply_preview': msg.replyPreview,
            'reply_sender': msg.replySender,
            'silent': msg.silent,
            'burn_seconds': msg.burnSeconds,
            'duration_sec': msg.durationSec,
            'waveform': msg.waveform,
            'crypto_tier': msg.cryptoTier.wire,
          }),
        );
        if (resp.statusCode == 201) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final serverMsg = QMessage.fromJson(data['message']);
          pts = (data['pts'] as num?)?.toInt() ?? pts;
          final list = List<QMessage>.from(messagesByChat[chat.id] ?? []);
          final idx = list.indexWhere((m) => m.id == tempId);
          if (idx >= 0) {
            list[idx] = serverMsg;
            messagesByChat[chat.id] = list;
            notifyListeners();
          }
        }
      } catch (_) {}
    } else if (chat.id == 'c_bot') {
      _simulateOfflineBotReply(msg.text);
    }
  }

  void _simulateOfflineBotReply(String text) {
    Future.delayed(const Duration(milliseconds: 350), () {
      final cmd = text.toLowerCase().trim();
      String reply;
      if (cmd.startsWith('/pq')) {
        reply = '🛡️ Post-Quantum Hybrid (PQXDH):\n• FIPS 203 ML-KEM-768 + X25519\n• HKDF-SHA256 + ChaCha20-Poly1305\n• حماية كاملة من هجمات Harvest-Now-Decrypt-Later.';
      } else if (cmd.startsWith('/cascade')) {
        reply = '👻 Phantom Vault Cascade:\n• NIST Level-5 ML-KEM-1024 + X25519\n• Power-of-two traffic padding\n• AES-256-GCM ∘ ChaCha20-Poly1305.';
      } else {
        reply = '🤖 شغال في الوضع المحلي مع محرك pqcrypto الحقيقي! افتح Crypto Lab لتجربة ML-KEM-768 و ML-KEM-1024 لايف.';
      }
      final botMsg = QMessage(
        id: 'bot_${DateTime.now().millisecondsSinceEpoch}',
        chatId: 'c_bot',
        senderId: 'u_bot',
        senderName: 'QGram Crypto Bot',
        text: reply,
        timestamp: DateTime.now().millisecondsSinceEpoch,
        status: 'read',
        cryptoTier: CryptoTier.pqHybrid,
      );
      messagesByChat['c_bot'] = [...(messagesByChat['c_bot'] ?? []), botMsg];
      _updateChatPreview('c_bot', botMsg);
      notifyListeners();
    });
  }

  Future<void> toggleReaction(QMessage msg, String emoji) async {
    final list = List<QReaction>.from(msg.reactions);
    final idx = list.indexWhere((r) => r.emoji == emoji);
    if (idx >= 0) {
      final r = list[idx];
      if (r.me) {
        if (r.count <= 1) {
          list.removeAt(idx);
        } else {
          list[idx] = QReaction(emoji: emoji, count: r.count - 1, me: false);
        }
      } else {
        list[idx] = QReaction(emoji: emoji, count: r.count + 1, me: true);
      }
    } else {
      list.add(QReaction(emoji: emoji, count: 1, me: true));
    }
    _replaceMessage(msg.chatId, msg.copyWith(reactions: list));
    notifyListeners();

    if (backendOnline) {
      unawaited(http.post(
        Uri.parse('$apiBase/api/chats/${msg.chatId}/messages/${msg.id}/react'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'emoji': emoji}),
      ));
    }
  }

  Future<void> deleteMessage(QMessage msg) async {
    messagesByChat[msg.chatId] = (messagesByChat[msg.chatId] ?? []).where((m) => m.id != msg.id).toList();
    notifyListeners();
    if (backendOnline) {
      unawaited(http.delete(Uri.parse('$apiBase/api/chats/${msg.chatId}/messages/${msg.id}')));
    }
  }

  Future<void> setChatCryptoTier(String chatId, CryptoTier tier, {int burnSeconds = 0}) async {
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx < 0) return;
    final nextFolders = Set<String>.from(chats[idx].folders);
    if (tier.isQuantumSafe) nextFolders.add('quantum');
    chats[idx] = chats[idx].copyWith(
      cryptoTier: tier,
      burnSeconds: burnSeconds,
      folders: nextFolders.toList(),
    );
    final sysMsg = QMessage(
      id: 'sys_${DateTime.now().microsecondsSinceEpoch}',
      chatId: chatId,
      senderId: 'system',
      senderName: 'QGram',
      text: isArabic
          ? 'تم ترقية تشفير المحادثة إلى: ${tier.fullName(true)}${burnSeconds > 0 ? ' • تدمير تلقائي: ${burnSeconds}ث' : ''}'
          : 'Encryption upgraded to: ${tier.fullName(false)}${burnSeconds > 0 ? ' • Burn timer: ${burnSeconds}s' : ''}',
      type: 'system',
      timestamp: DateTime.now().millisecondsSinceEpoch,
      cryptoTier: tier,
    );
    messagesByChat[chatId] = [...(messagesByChat[chatId] ?? []), sysMsg];
    notifyListeners();

    if (backendOnline) {
      unawaited(http.post(
        Uri.parse('$apiBase/api/chats/$chatId/crypto'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'tier': tier.wire, 'burn_seconds': burnSeconds}),
      ));
    }
  }

  void togglePinChat(String chatId) {
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx >= 0) {
      chats[idx] = chats[idx].copyWith(pinned: !chats[idx].pinned);
      notifyListeners();
    }
  }

  void toggleMuteChat(String chatId) {
    final idx = chats.indexWhere((c) => c.id == chatId);
    if (idx >= 0) {
      chats[idx] = chats[idx].copyWith(muted: !chats[idx].muted);
      notifyListeners();
    }
  }

  /// Executes REAL cryptographic benchmarks on both Go 1.24 backend (crypto/mlkem)
  /// AND local pure-Dart client (pqcrypto ML-KEM-768/1024 + X25519 + AES/ChaCha20).
  Future<void> runBenchmarks(String sample) async {
    benchmarking = true;
    notifyListeners();
    try {
      // 1. Run pure-Dart local benchmark across all 4 tiers.
      localBench = await QGramCryptoEngine.runLocalBenchmark(sample);
      // 2. Also query Go 1.24 native crypto/mlkem server benchmark if online.
      if (backendOnline) {
        final uri = Uri.parse('$apiBase/api/crypto/benchmark?sample=${Uri.encodeQueryComponent(sample)}');
        final resp = await http.get(uri).timeout(const Duration(seconds: 4));
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          serverBench = (data['results'] as List)
              .map((e) => QBenchResult.fromJson(e, 'Go 1.24 stdlib crypto/mlkem'))
              .toList();
        }
      }
    } catch (_) {}
    benchmarking = false;
    notifyListeners();
  }

  void startCall(QChat chat, {bool isVideo = false}) {
    _callTimer?.cancel();
    activeCall = QCallState(
      chat: chat,
      isVideo: isVideo,
      verificationEmojis: chat.cryptoTier == CryptoTier.phantomVault
          ? const ['👻', '🛡️', '⚛️', '🔥']
          : chat.cryptoTier == CryptoTier.pqHybrid
              ? const ['🛡️', '⚛️', '⚡', '🔐']
              : const ['🔒', '🔑', '✨', '💎'],
    );
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (activeCall != null) {
        activeCall = activeCall!.copyWith(elapsedSec: activeCall!.elapsedSec + 1);
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void toggleCallMute() {
    if (activeCall == null) return;
    activeCall = activeCall!.copyWith(muted: !activeCall!.muted);
    notifyListeners();
  }

  void toggleCallSpeaker() {
    if (activeCall == null) return;
    activeCall = activeCall!.copyWith(speaker: !activeCall!.speaker);
    notifyListeners();
  }

  void toggleCallCamera() {
    if (activeCall == null) return;
    activeCall = activeCall!.copyWith(cameraOn: !activeCall!.cameraOn);
    notifyListeners();
  }

  void endCall() {
    _callTimer?.cancel();
    _callTimer = null;
    activeCall = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    _wsSub?.cancel();
    _ws?.sink.close();
    super.dispose();
  }
}
