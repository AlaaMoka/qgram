import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'voice_waveform.dart';

/// Telegram-grade message bubble with custom curved tail, swipe-to-reply,
/// quick reactions, reply quote, crypto shield badge, voice waveform, and burn timer.
class MessageBubble extends StatefulWidget {
  final QMessage message;
  final QGramPalette palette;
  final bool isArabic;
  final bool showSenderName;
  final VoidCallback onReply;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<String> onReact;
  final VoidCallback onInspectEnvelope;

  const MessageBubble({
    super.key,
    required this.message,
    required this.palette,
    required this.isArabic,
    required this.showSenderName,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
    required this.onReact,
    required this.onInspectEnvelope,
  });

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> {
  double _dragDx = 0;
  bool _hovered = false;

  static const _quickEmojis = ['❤️', '🔥', '👍', '⚡', '🛡️', '😍'];

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final p = widget.palette;

    if (msg.type == 'system') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 28),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: p.isDark ? Colors.black.withValues(alpha: 0.42) : Colors.white.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: msg.cryptoTier.colorA.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(msg.cryptoTier.icon, size: 14, color: msg.cryptoTier.colorA),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    msg.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: p.textSecondary, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isOut = msg.isOutgoing;
    final textColor = isOut ? Colors.white : p.textPrimary;
    final metaColor = isOut ? Colors.white.withValues(alpha: 0.74) : p.textMuted;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onHorizontalDragUpdate: (d) {
          setState(() => _dragDx = (_dragDx + d.delta.dx).clamp(-56.0, 56.0));
        },
        onHorizontalDragEnd: (_) {
          if (_dragDx.abs() > 36) widget.onReply();
          setState(() => _dragDx = 0);
        },
        onSecondaryTapDown: (d) => _showContextMenu(context, d.globalPosition),
        onLongPressStart: (d) => _showContextMenu(context, d.globalPosition),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                mainAxisAlignment: isOut ? MainAxisAlignment.end : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isOut && _hovered) _hoverActions(p),
                  Flexible(
                    child: Transform.translate(
                      offset: Offset(_dragDx, 0),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: isOut ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.fromLTRB(13, 8, 13, 7),
                              decoration: BoxDecoration(
                                gradient: isOut
                                    ? LinearGradient(
                                        colors: [p.outgoingBubble, p.outgoingBubbleEnd],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      )
                                    : null,
                                color: isOut ? null : p.incomingBubble,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(18),
                                  topRight: const Radius.circular(18),
                                  bottomLeft: Radius.circular(isOut ? 18 : 5),
                                  bottomRight: Radius.circular(isOut ? 5 : 18),
                                ),
                                border: Border.all(
                                  color: isOut
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : p.border,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (isOut ? p.outgoingBubble : Colors.black).withValues(alpha: isOut ? 0.28 : 0.16),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.showSenderName && !isOut)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Text(
                                        msg.senderName,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: msg.cryptoTier.colorA,
                                        ),
                                      ),
                                    ),
                                  if (msg.replyPreview.isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: isOut ? 0.2 : 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border(
                                          right: widget.isArabic
                                              ? BorderSide(color: isOut ? Colors.white70 : p.accentSecondary, width: 3)
                                              : BorderSide.none,
                                          left: !widget.isArabic
                                              ? BorderSide(color: isOut ? Colors.white70 : p.accentSecondary, width: 3)
                                              : BorderSide.none,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            msg.replySender.isEmpty ? 'Reply' : msg.replySender,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: isOut ? Colors.white : p.accentSecondary,
                                            ),
                                          ),
                                          Text(
                                            msg.replyPreview,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 11.5, color: metaColor),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (msg.type == 'voice')
                                    VoiceWaveform(
                                      bars: msg.waveform,
                                      durationSec: msg.durationSec > 0 ? msg.durationSec : 34,
                                      activeColor: isOut ? Colors.white : p.accentSecondary,
                                      inactiveColor: (isOut ? Colors.white : p.textMuted).withValues(alpha: 0.35),
                                      buttonBg: isOut ? Colors.white24 : p.accent,
                                      textColor: textColor,
                                    )
                                  else if (msg.type == 'video_note')
                                    Container(
                                      width: 170,
                                      height: 170,
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          colors: [msg.cryptoTier.colorA, msg.cryptoTier.colorB, const Color(0xFF090D16)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        border: Border.all(color: msg.cryptoTier.colorA, width: 3),
                                      ),
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          const Icon(Icons.videocam_rounded, size: 54, color: Colors.white70),
                                          Positioned(
                                            bottom: 14,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '${formatDuration(msg.durationSec > 0 ? msg.durationSec : 18)} • PQ',
                                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    SelectableText(
                                      msg.text,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        height: 1.42,
                                        color: textColor,
                                      ),
                                    ),
                                  const SizedBox(height: 5),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    alignment: WrapAlignment.end,
                                    children: [
                                      if (msg.cryptoTier.isQuantumSafe)
                                        GestureDetector(
                                          onTap: widget.onInspectEnvelope,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.24),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: msg.cryptoTier.colorA.withValues(alpha: 0.55)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(msg.cryptoTier.icon, size: 10, color: isOut ? Colors.white : msg.cryptoTier.colorA),
                                                const SizedBox(width: 3),
                                                Text(
                                                  msg.cryptoTier == CryptoTier.phantomVault
                                                      ? (msg.envelope != null && msg.envelope!.paddedSize > 0
                                                          ? 'V-1024 · PAD ${msg.envelope!.paddedSize}B'
                                                          : 'VAULT-1024')
                                                      : 'PQ-768',
                                                  style: TextStyle(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: isOut ? Colors.white : msg.cryptoTier.colorA,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      if (msg.burnSeconds > 0)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.local_fire_department_rounded, size: 11, color: Colors.amberAccent.shade200),
                                            Text('${msg.burnSeconds}s', style: TextStyle(fontSize: 10, color: Colors.amberAccent.shade200, fontWeight: FontWeight.w600)),
                                          ],
                                        ),
                                      if (msg.silent)
                                        Icon(Icons.notifications_off_rounded, size: 11, color: metaColor),
                                      if (msg.edited)
                                        Text(widget.isArabic ? 'معدّلة' : 'edited', style: TextStyle(fontSize: 10, color: metaColor, fontStyle: FontStyle.italic)),
                                      if (msg.pinned)
                                        Icon(Icons.push_pin_rounded, size: 11, color: metaColor),
                                      Text(formatTimeShort(msg.timestamp), style: TextStyle(fontSize: 10.5, color: metaColor)),
                                      if (isOut) _statusTicks(msg.status, metaColor),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (msg.reactions.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Wrap(
                                  spacing: 5,
                                  children: msg.reactions.map((r) {
                                    return GestureDetector(
                                      onTap: () => widget.onReact(r.emoji),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 160),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: r.me ? p.accent.withValues(alpha: 0.28) : p.bgSurface.withValues(alpha: 0.9),
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(
                                            color: r.me ? p.accent : p.border,
                                          ),
                                        ),
                                        child: Text(
                                          '${r.emoji} ${r.count}',
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: p.textPrimary),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!isOut && _hovered) _hoverActions(p),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hoverActions(QGramPalette p) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: p.bgSurface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ..._quickEmojis.take(3).map((e) => InkWell(
                onTap: () => widget.onReact(e),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(e, style: const TextStyle(fontSize: 14)),
                ),
              )),
          InkWell(
            onTap: widget.onReply,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(Icons.reply_rounded, size: 16, color: p.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusTicks(String status, Color metaColor) {
    if (status == 'pending') {
      return Icon(Icons.schedule_rounded, size: 13, color: metaColor);
    }
    if (status == 'sent') {
      return Icon(Icons.done_rounded, size: 14, color: metaColor);
    }
    return Icon(
      Icons.done_all_rounded,
      size: 14,
      color: status == 'read' ? const Color(0xFF7DD3FC) : metaColor,
    );
  }

  void _showContextMenu(BuildContext context, Offset pos) {
    final p = widget.palette;
    final ar = widget.isArabic;
    showMenu<String>(
      context: context,
      color: p.bgSurface,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 1, pos.dy + 1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.border)),
      items: [
        PopupMenuItem(
          enabled: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _quickEmojis
                .map((e) => InkWell(
                      onTap: () {
                        Navigator.pop(context);
                        widget.onReact(e);
                      },
                      child: Padding(padding: const EdgeInsets.all(4), child: Text(e, style: const TextStyle(fontSize: 20))),
                    ))
                .toList(),
          ),
        ),
        PopupMenuItem(value: 'reply', child: Row(children: [Icon(Icons.reply_rounded, size: 18, color: p.textSecondary), const SizedBox(width: 10), Text(ar ? 'رد' : 'Reply')])),
        if (widget.message.isOutgoing)
          PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_rounded, size: 18, color: p.textSecondary), const SizedBox(width: 10), Text(ar ? 'تعديل' : 'Edit')])),
        PopupMenuItem(value: 'inspect', child: Row(children: [Icon(Icons.shield_outlined, size: 18, color: widget.message.cryptoTier.colorA), const SizedBox(width: 10), Text(ar ? 'فحص التشفير' : 'Inspect Envelope')])),
        PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline_rounded, size: 18, color: p.danger), const SizedBox(width: 10), Text(ar ? 'حذف' : 'Delete', style: TextStyle(color: p.danger))])),
      ],
    ).then((v) {
      if (v == 'reply') widget.onReply();
      if (v == 'edit') widget.onEdit();
      if (v == 'inspect') widget.onInspectEnvelope();
      if (v == 'delete') widget.onDelete();
    });
  }
}
