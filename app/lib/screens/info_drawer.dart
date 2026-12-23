import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/chat_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/safety_grid.dart';

/// Right-hand Telegram Profile / Group Info Drawer showing Bio, Security Keys, Media tabs & actions.
class InfoDrawer extends StatelessWidget {
  final ChatController controller;
  final QChat chat;
  final VoidCallback onOpenCryptoLab;

  const InfoDrawer({
    super.key,
    required this.controller,
    required this.chat,
    required this.onOpenCryptoLab,
  });

  @override
  Widget build(BuildContext context) {
    final p = controller.palette;
    final ar = controller.isArabic;
    final peer = controller.userForChat(chat);

    return Container(
      width: 300,
      decoration: BoxDecoration(
        color: p.bgSidebar,
        border: Border(
          left: ar ? BorderSide.none : BorderSide(color: p.border),
          right: ar ? BorderSide(color: p.border) : BorderSide.none,
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
            child: Row(
              children: [
                Text(ar ? 'معلومات المحادثة' : 'Chat Info', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700, fontSize: 15)),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: p.textSecondary, size: 20),
                  onPressed: controller.toggleInfoDrawer,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [hexToColor(chat.avatarColor), chat.cryptoTier.colorA],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [BoxShadow(color: chat.cryptoTier.colorA.withValues(alpha: 0.3), blurRadius: 20)],
                    ),
                    child: Center(child: Text(chat.initials, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800))),
                  ),
                ),
                const SizedBox(height: 14),
                Text(chat.title, textAlign: TextAlign.center, style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 16.5)),
                const SizedBox(height: 3),
                Text(
                  chat.username.isNotEmpty ? chat.username : chat.subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.accentSecondary, fontSize: 12.5),
                ),
                if (chat.bio.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: p.bgSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.border)),
                    child: Text(chat.bio, style: TextStyle(color: p.textSecondary, fontSize: 12.5, height: 1.4)),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _actionPill(chat.muted ? Icons.volume_off_rounded : Icons.notifications_rounded, ar ? 'كتم' : 'Mute', p, () => controller.toggleMuteChat(chat.id)),
                    _actionPill(Icons.push_pin_rounded, ar ? 'تثبيت' : 'Pin', p, () => controller.togglePinChat(chat.id)),
                    _actionPill(Icons.call_rounded, ar ? 'اتصال' : 'Call', p, () => controller.startCall(chat)),
                  ],
                ),
                const SizedBox(height: 18),
                // Security Card
                InkWell(
                  onTap: onOpenCryptoLab,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        colors: [chat.cryptoTier.colorA.withValues(alpha: 0.18), chat.cryptoTier.colorB.withValues(alpha: 0.08)],
                      ),
                      border: Border.all(color: chat.cryptoTier.colorA.withValues(alpha: 0.45)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(chat.cryptoTier.icon, color: chat.cryptoTier.colorA, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(chat.cryptoTier.shortLabel, style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 13.5)),
                            ),
                            Icon(Icons.chevron_right_rounded, color: p.textSecondary, size: 18),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Center(
                          child: SafetyGrid(
                            values: peer?.safetyGrid ?? const [1, 4, 7, 9, 2, 11, 13, 5, 6, 8, 12, 3, 14, 10, 0, 15],
                            size: 96,
                            colorA: chat.cryptoTier.colorA,
                            colorB: chat.cryptoTier.colorB,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          ar ? 'اضغط لتغيير مستوى التشفير أو تشغيل اختبار الكوانتم' : 'Tap to upgrade encryption or run PQ benchmark',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textSecondary, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(ar ? 'الوسائط والملفات' : 'Shared Media & Files', style: TextStyle(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                _mediaTile(Icons.photo_library_rounded, ar ? 'الصور والفيديوهات' : 'Photos & Videos', '14', p),
                _mediaTile(Icons.insert_drive_file_rounded, ar ? 'الملفات المشفّرة' : 'Encrypted Files', '6', p),
                _mediaTile(Icons.link_rounded, ar ? 'الروابط' : 'Shared Links', '23', p),
                _mediaTile(Icons.mic_rounded, ar ? 'الرسائل الصوتية' : 'Voice Messages', '8', p),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionPill(IconData icon, String label, QGramPalette p, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 76,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: p.bgSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.border)),
        child: Column(
          children: [
            Icon(icon, size: 19, color: p.accentSecondary),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 11, color: p.textPrimary, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _mediaTile(IconData icon, String label, String count, QGramPalette p) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: p.bgSurface, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.border)),
        child: Row(
          children: [
            Icon(icon, size: 18, color: p.accentSecondary),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: TextStyle(color: p.textPrimary, fontSize: 12.5))),
            Text(count, style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
