import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Rich Telegram chat list tile with online glow, crypto tier badge, unread count, pinned & mute icons.
class ChatListItem extends StatelessWidget {
  final QChat chat;
  final bool selected;
  final QGramPalette palette;
  final VoidCallback onTap;

  const ChatListItem({
    super.key,
    required this.chat,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final avatarBg = hexToColor(chat.avatarColor);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: selected
                  ? LinearGradient(
                      colors: [p.accent.withValues(alpha: 0.28), p.accentSecondary.withValues(alpha: 0.16)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    )
                  : null,
              border: selected ? Border.all(color: p.accent.withValues(alpha: 0.45)) : Border.all(color: Colors.transparent),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [avatarBg, avatarBg.withValues(alpha: 0.7)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: chat.cryptoTier.isQuantumSafe
                            ? [BoxShadow(color: chat.cryptoTier.colorA.withValues(alpha: 0.35), blurRadius: 10)]
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          chat.initials,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                      ),
                    ),
                    if (chat.online)
                      Positioned(
                        right: 1,
                        bottom: 1,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.online,
                            border: Border.all(color: p.bgSidebar, width: 2.2),
                          ),
                        ),
                      ),
                    if (chat.cryptoTier.isQuantumSafe)
                      Positioned(
                        left: -2,
                        top: -2,
                        child: Container(
                          width: 19,
                          height: 19,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: chat.cryptoTier.gradient,
                            border: Border.all(color: p.bgSidebar, width: 1.8),
                          ),
                          child: Icon(chat.cryptoTier.icon, size: 10, color: Colors.white),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (chat.kind == 'channel')
                            Padding(
                              padding: const EdgeInsets.only(right: 4, left: 4),
                              child: Icon(Icons.campaign_rounded, size: 15, color: p.accentSecondary),
                            )
                          else if (chat.kind == 'group')
                            Padding(
                              padding: const EdgeInsets.only(right: 4, left: 4),
                              child: Icon(Icons.group_rounded, size: 14, color: p.textSecondary),
                            ),
                          Expanded(
                            child: Text(
                              chat.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                          if (chat.verified)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Icon(Icons.verified_rounded, size: 15, color: p.accentSecondary),
                            ),
                          const SizedBox(width: 4),
                          Text(
                            chat.lastTime > 0 ? formatTimeShort(chat.lastTime) : '',
                            style: TextStyle(
                              fontSize: 11,
                              color: chat.unreadCount > 0 ? p.accentSecondary : p.textMuted,
                              fontWeight: chat.unreadCount > 0 ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (chat.lastOutgoing)
                            Padding(
                              padding: const EdgeInsets.only(right: 4, left: 4),
                              child: Icon(Icons.done_all_rounded, size: 14, color: p.accentSecondary),
                            ),
                          Expanded(
                            child: Text(
                              chat.lastMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.8, color: p.textSecondary),
                            ),
                          ),
                          if (chat.muted)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Icon(Icons.volume_off_rounded, size: 14, color: p.textMuted),
                            ),
                          if (chat.pinned && chat.unreadCount == 0)
                            Icon(Icons.push_pin_rounded, size: 14, color: p.textMuted),
                          if (chat.unreadCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                gradient: chat.muted ? null : LinearGradient(colors: [p.accent, p.accentSecondary]),
                                color: chat.muted ? p.textMuted.withValues(alpha: 0.35) : null,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${chat.unreadCount}',
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
