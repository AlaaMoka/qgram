import 'dart:ui';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/chat_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/aurora_wallpaper.dart';
import '../widgets/call_overlay.dart';
import '../widgets/chat_composer.dart';
import '../widgets/chat_list_item.dart';
import '../widgets/crypto_lab_sheet.dart';
import '../widgets/message_bubble.dart';
import '../widgets/stories_bar.dart';
import 'info_drawer.dart';
import 'settings_sheet.dart';

/// Adaptive Telegram Desktop/Web split layout & smooth Mobile single-pane shell.
class HomeShell extends StatefulWidget {
  final ChatController controller;

  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _openCryptoLab(QChat chat) {
    showDialog(
      context: context,
      builder: (_) => CryptoLabDialog(controller: widget.controller, chat: chat),
    );
  }

  void _openSettings() {
    showDialog(
      context: context,
      builder: (_) => SettingsDialog(controller: widget.controller),
    );
  }

  IconData _folderIcon(String name) {
    switch (name) {
      case 'shield':
        return Icons.shield_rounded;
      case 'person':
        return Icons.person_rounded;
      case 'group':
        return Icons.group_rounded;
      case 'campaign':
        return Icons.campaign_rounded;
      case 'smart_toy':
        return Icons.smart_toy_rounded;
      default:
        return Icons.chat_bubble_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final p = c.palette;
        final ar = c.isArabic;
        final width = MediaQuery.of(context).size.width;
        final isWide = width >= 860;
        final showRail = width >= 1060;
        final selectedChat = c.selectedChat;

        return Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: p.bgBase,
            body: Stack(
              children: [
                Row(
                  children: [
                    if (showRail) _buildFolderRail(c, p, ar),
                    if (isWide || selectedChat == null)
                      SizedBox(
                        width: isWide ? 350 : width,
                        child: _buildChatListPane(c, p, ar, showRail),
                      ),
                    if (isWide || selectedChat != null)
                      Expanded(
                        child: selectedChat == null
                            ? _buildEmptyCanvas(p, ar)
                            : _buildChatCanvas(c, p, ar, selectedChat, isWide),
                      ),
                    if (isWide && c.showInfoDrawer && selectedChat != null && width >= 1180)
                      InfoDrawer(
                        controller: c,
                        chat: selectedChat,
                        onOpenCryptoLab: () => _openCryptoLab(selectedChat),
                      ),
                  ],
                ),
                if (c.activeCall != null)
                  Positioned.fill(
                    child: CallOverlay(
                      call: c.activeCall!,
                      onToggleMute: c.toggleCallMute,
                      onToggleSpeaker: c.toggleCallSpeaker,
                      onToggleCamera: c.toggleCallCamera,
                      onEnd: c.endCall,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Slim Telegram Desktop left/right folder navigation rail.
  Widget _buildFolderRail(ChatController c, QGramPalette p, bool ar) {
    return Container(
      width: 72,
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF050810) : const Color(0xFFE4ECF7),
        border: Border(
          left: ar ? BorderSide(color: p.border) : BorderSide.none,
          right: ar ? BorderSide.none : BorderSide(color: p.border),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            // Brand emblem
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(colors: [p.accent, p.accentSecondary], begin: Alignment.topLeft, end: Alignment.bottomRight),
                boxShadow: [BoxShadow(color: p.accent.withValues(alpha: 0.45), blurRadius: 14)],
              ),
              child: const Center(
                child: Text('Q', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                children: c.folders.map((f) {
                  final active = c.activeFolder == f.id;
                  final unread = c.unreadForFolder(f.id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => c.setFolder(f.id),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: active ? p.accent.withValues(alpha: 0.24) : Colors.transparent,
                          border: Border.all(color: active ? p.accent.withValues(alpha: 0.5) : Colors.transparent),
                        ),
                        child: Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  _folderIcon(f.icon),
                                  size: 21,
                                  color: active ? p.accentSecondary : p.textMuted,
                                ),
                                if (unread > 0)
                                  Positioned(
                                    right: -9,
                                    top: -6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(color: p.unreadBadge, borderRadius: BorderRadius.circular(8)),
                                      child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              f.label(ar),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 9.5, color: active ? p.textPrimary : p.textMuted, fontWeight: active ? FontWeight.w700 : FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            IconButton(
              onPressed: c.toggleLanguage,
              tooltip: ar ? 'Switch to English' : 'التبديل للعربية',
              icon: Text(ar ? 'EN' : 'ع', style: TextStyle(color: p.accentSecondary, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
            IconButton(
              onPressed: _openSettings,
              tooltip: ar ? 'الإعدادات' : 'Settings',
              icon: Icon(Icons.settings_rounded, color: p.textSecondary),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildChatListPane(ChatController c, QGramPalette p, bool ar, bool hasRail) {
    final chats = c.filteredChats;
    return Container(
      decoration: BoxDecoration(
        color: p.bgSidebar,
        border: Border(
          left: ar ? BorderSide(color: p.border) : BorderSide.none,
          right: ar ? BorderSide.none : BorderSide(color: p.border),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 10, 6),
              child: Row(
                children: [
                  Text(
                    'QGram',
                    style: TextStyle(color: p.textPrimary, fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: -0.4),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF06B6D4)]),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('PQ', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                  const Spacer(),
                  if (!hasRail)
                    IconButton(
                      onPressed: c.toggleLanguage,
                      icon: Text(ar ? 'EN' : 'ع', style: TextStyle(color: p.accentSecondary, fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                  // Connection status indicator
                  Tooltip(
                    message: c.backendOnline ? 'Live Go 1.24 + ML-KEM Backend Connected' : 'Local Mode (Dart PQ Active)',
                    child: Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.backendOnline ? const Color(0xFF10B981) : Colors.amberAccent,
                        boxShadow: [
                          BoxShadow(color: (c.backendOnline ? const Color(0xFF10B981) : Colors.amberAccent).withValues(alpha: 0.6), blurRadius: 8),
                        ],
                      ),
                    ),
                  ),
                  if (!hasRail)
                    IconButton(
                      onPressed: _openSettings,
                      icon: Icon(Icons.settings_rounded, color: p.textSecondary, size: 21),
                    ),
                ],
              ),
            ),
            // Search bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: TextField(
                onChanged: c.setSearch,
                style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded, color: p.textMuted, size: 20),
                  hintText: ar ? 'بحث في المحادثات والرسائل...' : 'Search chats & messages...',
                  hintStyle: TextStyle(color: p.textMuted, fontSize: 13),
                  filled: true,
                  fillColor: p.bgInput,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                ),
              ),
            ),
            // Stories Rail
            StoriesBar(
              stories: c.stories,
              palette: p,
              isArabic: ar,
              onOpenStory: (st) {
                c.markStoryViewed(st.id);
                showDialog(context: context, builder: (_) => StoryViewerDialog(story: st));
              },
            ),
            // Compact folder chips when slim rail is hidden
            if (!hasRail)
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: c.folders.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final f = c.folders[i];
                    final active = c.activeFolder == f.id;
                    return ChoiceChip(
                      label: Text(f.label(ar), style: const TextStyle(fontSize: 11.5)),
                      selected: active,
                      selectedColor: p.accent.withValues(alpha: 0.35),
                      onSelected: (_) => c.setFolder(f.id),
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
              ),
            const SizedBox(height: 4),
            Divider(height: 1, color: p.border),
            // Dialog List
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: chats.length,
                itemBuilder: (_, i) {
                  final chat = chats[i];
                  return ChatListItem(
                    chat: chat,
                    selected: chat.id == c.selectedChatId,
                    palette: p,
                    onTap: () {
                      c.selectChat(chat.id);
                      _scrollToBottom();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCanvas(QGramPalette p, bool ar) {
    return AuroraWallpaper(
      palette: p,
      animated: widget.controller.animatedWallpaper,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          decoration: BoxDecoration(
            color: p.bgGlass,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
          ),
          child: Text(
            ar ? 'اختر محادثة للبدء بالتشفير الكمي 🛡️' : 'Select a chat to start messaging securely 🛡️',
            style: TextStyle(color: p.textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _buildChatCanvas(ChatController c, QGramPalette p, bool ar, QChat chat, bool isWide) {
    final msgs = c.activeMessages;

    return AuroraWallpaper(
      palette: p,
      animated: c.animatedWallpaper,
      child: Column(
        children: [
          // Frosted Glass Header
          ClipRRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: p.bgGlass,
                  border: Border(bottom: BorderSide(color: p.border)),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      if (!isWide)
                        IconButton(
                          icon: Icon(Icons.arrow_back_rounded, color: p.textPrimary),
                          onPressed: () {
                            c.selectedChatId = null;
                            c.clearComposerState();
                            setState(() {});
                          },
                        ),
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: hexToColor(chat.avatarColor),
                        child: Text(chat.initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            if (isWide) {
                              c.toggleInfoDrawer();
                            } else {
                              _openCryptoLab(chat);
                            }
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      chat.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 15),
                                    ),
                                  ),
                                  if (chat.verified) ...[
                                    const SizedBox(width: 5),
                                    Icon(Icons.verified_rounded, size: 15, color: p.accentSecondary),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                chat.online ? (ar ? 'متصل الآن' : 'online') : chat.subtitle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: chat.online ? p.online : p.textSecondary,
                                  fontWeight: chat.online ? FontWeight.w600 : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Glowing Crypto Shield button opening Post-Quantum Crypto Lab!
                      InkWell(
                        onTap: () => _openCryptoLab(chat),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: chat.cryptoTier.gradient,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [BoxShadow(color: chat.cryptoTier.colorA.withValues(alpha: 0.35), blurRadius: 12)],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(chat.cryptoTier.icon, size: 15, color: Colors.white),
                              const SizedBox(width: 5),
                              Text(
                                chat.cryptoTier.label(ar),
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: () => c.startCall(chat, isVideo: false),
                        icon: Icon(Icons.call_rounded, color: p.textSecondary, size: 21),
                        tooltip: ar ? 'مكالمة صوتية مشفرة' : 'Voice call',
                      ),
                      IconButton(
                        onPressed: () => c.startCall(chat, isVideo: true),
                        icon: Icon(Icons.videocam_rounded, color: p.textSecondary, size: 22),
                        tooltip: ar ? 'مكالمة فيديو مشفرة' : 'Video call',
                      ),
                      if (isWide)
                        IconButton(
                          onPressed: c.toggleInfoDrawer,
                          icon: Icon(Icons.view_sidebar_rounded, color: c.showInfoDrawer ? p.accentSecondary : p.textSecondary, size: 20),
                          tooltip: ar ? 'معلومات المحادثة' : 'Chat info',
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Pinned Message Banner
          if (chat.pinnedPreview.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: p.bgGlass,
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  Container(width: 3, height: 26, decoration: BoxDecoration(color: p.accentSecondary, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 10),
                  Icon(Icons.push_pin_rounded, size: 14, color: p.accentSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      chat.pinnedPreview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textSecondary, fontSize: 12.2, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          // Message List
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(vertical: 14),
              itemCount: msgs.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: p.isDark ? Colors.black38 : Colors.white70,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.border),
                      ),
                      child: Text(
                        ar ? 'اليوم • ${chat.cryptoTier.fullName(true)}' : 'Today • ${chat.cryptoTier.shortLabel}',
                        style: TextStyle(fontSize: 11, color: p.textSecondary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  );
                }
                final msg = msgs[i - 1];
                return MessageBubble(
                  message: msg,
                  palette: p,
                  isArabic: ar,
                  showSenderName: chat.kind == 'group' || chat.kind == 'channel',
                  onReply: () => c.startReply(msg),
                  onEdit: () => c.startEdit(msg),
                  onDelete: () => c.deleteMessage(msg),
                  onReact: (emoji) => c.toggleReaction(msg, emoji),
                  onInspectEnvelope: () => showEnvelopeInspector(context, msg, p, ar),
                );
              },
            ),
          ),
          // Composer
          ChatComposer(
            palette: p,
            isArabic: ar,
            activeTier: chat.cryptoTier,
            silentSend: c.silentSend,
            replyingTo: c.replyingTo,
            editingMsg: c.editingMsg,
            onSendText: (txt) {
              c.sendMessage(txt);
              _scrollToBottom();
            },
            onSendVoice: () {
              c.sendMessage(
                ar ? 'رسالة صوتية مشفرة' : 'Encrypted voice note',
                type: 'voice',
                durationSec: 26,
                waveform: const [16, 32, 60, 48, 84, 72, 38, 64, 92, 56, 30, 44, 76, 66, 28, 52, 80, 40, 24],
              );
              _scrollToBottom();
            },
            onSendVideoNote: () {
              c.sendMessage(
                ar ? 'رسالة فيديو دائرية مشفرة' : 'Encrypted video note',
                type: 'video_note',
                durationSec: 18,
              );
              _scrollToBottom();
            },
            onToggleSilent: c.toggleSilentSend,
            onClearBanner: c.clearComposerState,
            onOpenCryptoLab: () => _openCryptoLab(chat),
          ),
        ],
      ),
    );
  }
}
