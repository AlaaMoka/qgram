import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Glassmorphic Telegram composer with reply/edit bar, emoji tray, attachment sheet,
/// silent send toggle, crypto tier pill, and animated send/voice/video morph button.
class ChatComposer extends StatefulWidget {
  final QGramPalette palette;
  final bool isArabic;
  final CryptoTier activeTier;
  final bool silentSend;
  final QMessage? replyingTo;
  final QMessage? editingMsg;
  final ValueChanged<String> onSendText;
  final VoidCallback onSendVoice;
  final VoidCallback onSendVideoNote;
  final VoidCallback onToggleSilent;
  final VoidCallback onClearBanner;
  final VoidCallback onOpenCryptoLab;

  const ChatComposer({
    super.key,
    required this.palette,
    required this.isArabic,
    required this.activeTier,
    required this.silentSend,
    required this.replyingTo,
    required this.editingMsg,
    required this.onSendText,
    required this.onSendVoice,
    required this.onSendVideoNote,
    required this.onToggleSilent,
    required this.onClearBanner,
    required this.onOpenCryptoLab,
  });

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _ctrl = TextEditingController();
  bool _showEmoji = false;
  bool _videoMode = false;

  static const _emojis = [
    '😀', '😂', '😍', '🔥', '🚀', '🛡️', '🔐', '⚛️', '💎', '✨',
    '❤️', '👏', '🙌', '⚡', '🤖', '👻', '🎉', '😎', '🤔', '💯',
    '🌙', '⭐', '🎯', '📱',
  ];

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editingMsg != null && widget.editingMsg?.id != oldWidget.editingMsg?.id) {
      _ctrl.text = widget.editingMsg!.text;
      _ctrl.selection = TextSelection.fromPosition(TextPosition(offset: _ctrl.text.length));
    }
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    widget.onSendText(text);
    _ctrl.clear();
    setState(() {});
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final ar = widget.isArabic;
    final hasText = _ctrl.text.trim().isNotEmpty;

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: p.bgGlass,
            border: Border(top: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.replyingTo != null || widget.editingMsg != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.bgSurface.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.accent.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.editingMsg != null ? Icons.edit_rounded : Icons.reply_rounded,
                        size: 18,
                        color: p.accentSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.editingMsg != null
                                  ? (ar ? 'تعديل الرسالة' : 'Editing message')
                                  : (ar ? 'رد على ${widget.replyingTo!.senderName}' : 'Reply to ${widget.replyingTo!.senderName}'),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.accentSecondary),
                            ),
                            Text(
                              (widget.editingMsg ?? widget.replyingTo!).text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, size: 18, color: p.textMuted),
                        onPressed: widget.onClearBanner,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              if (_showEmoji)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.bgSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _emojis.map((e) {
                      return InkWell(
                        onTap: () {
                          _ctrl.text += e;
                          _ctrl.selection = TextSelection.fromPosition(TextPosition(offset: _ctrl.text.length));
                          setState(() {});
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Text(e, style: const TextStyle(fontSize: 22)),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.bgInput,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: p.border),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => setState(() => _showEmoji = !_showEmoji),
                            icon: Icon(
                              _showEmoji ? Icons.keyboard_rounded : Icons.sentiment_satisfied_alt_rounded,
                              color: _showEmoji ? p.accentSecondary : p.textSecondary,
                            ),
                            tooltip: ar ? 'إيموجي' : 'Emoji',
                          ),
                          Expanded(
                            child: TextField(
                              controller: _ctrl,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) => _submit(),
                              style: TextStyle(color: p.textPrimary, fontSize: 14.5),
                              decoration: InputDecoration(
                                hintText: ar ? 'اكتب رسالة مشفرة...' : 'Write an encrypted message...',
                                hintStyle: TextStyle(color: p.textMuted, fontSize: 14),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                          // Live encryption tier pill inside composer!
                          GestureDetector(
                            onTap: widget.onOpenCryptoLab,
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: widget.activeTier.gradient,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(widget.activeTier.icon, size: 12, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    widget.activeTier.label(ar),
                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: widget.onToggleSilent,
                            icon: Icon(
                              widget.silentSend ? Icons.notifications_off_rounded : Icons.notifications_none_rounded,
                              size: 20,
                              color: widget.silentSend ? Colors.amberAccent : p.textMuted,
                            ),
                            tooltip: ar ? 'إرسال صامت' : 'Silent send',
                          ),
                          IconButton(
                            onPressed: () => _showAttachSheet(context),
                            icon: Icon(Icons.attach_file_rounded, color: p.textSecondary),
                            tooltip: ar ? 'إرفاق' : 'Attach',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      if (hasText) {
                        _submit();
                      } else if (_videoMode) {
                        widget.onSendVideoNote();
                      } else {
                        widget.onSendVoice();
                      }
                    },
                    onLongPress: () => setState(() => _videoMode = !_videoMode),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: hasText ? [p.accent, p.accentSecondary] : [widget.activeTier.colorA, widget.activeTier.colorB],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (hasText ? p.accent : widget.activeTier.colorA).withValues(alpha: 0.4),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        hasText
                            ? Icons.send_rounded
                            : (_videoMode ? Icons.videocam_rounded : Icons.mic_rounded),
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAttachSheet(BuildContext context) {
    final p = widget.palette;
    final ar = widget.isArabic;
    showModalBottomSheet(
      context: context,
      backgroundColor: p.bgSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 18,
          runSpacing: 18,
          alignment: WrapAlignment.center,
          children: [
            _attachTile(Icons.mic_rounded, ar ? 'رسالة صوتية' : 'Voice Note', const Color(0xFF06B6D4), () {
              Navigator.pop(context);
              widget.onSendVoice();
            }),
            _attachTile(Icons.videocam_rounded, ar ? 'فيديو دائري' : 'Video Note', const Color(0xFF8B5CF6), () {
              Navigator.pop(context);
              widget.onSendVideoNote();
            }),
            _attachTile(Icons.shield_rounded, ar ? 'مختبر التشفير' : 'Crypto Lab', const Color(0xFFF43F5E), () {
              Navigator.pop(context);
              widget.onOpenCryptoLab();
            }),
          ],
        ),
      ),
    );
  }

  Widget _attachTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: 96,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.2), border: Border.all(color: color.withValues(alpha: 0.5))),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(fontSize: 12, color: widget.palette.textPrimary, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
