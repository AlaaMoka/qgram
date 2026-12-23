import 'package:flutter/material.dart';
import '../services/chat_controller.dart';
import '../theme/app_theme.dart';

/// Telegram-style Settings & Theme Studio dialog (4 themes, animated wallpaper, RTL/LTR, sync diagnostics).
class SettingsDialog extends StatelessWidget {
  final ChatController controller;

  const SettingsDialog({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) {
        final p = controller.palette;
        final ar = controller.isArabic;
        return Dialog(
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
            child: Container(
              decoration: BoxDecoration(
                color: p.bgSidebar,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 12, 14),
                    child: Row(
                      children: [
                        Icon(Icons.tune_rounded, color: p.accentSecondary),
                        const SizedBox(width: 10),
                        Text(ar ? 'الإعدادات واستوديو التصميم' : 'Settings & Theme Studio', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 17)),
                        const Spacer(),
                        IconButton(icon: Icon(Icons.close_rounded, color: p.textSecondary), onPressed: () => Navigator.pop(context)),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: p.border),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Text(ar ? 'اختر الثيم البصري' : 'Choose Visual Theme', style: TextStyle(color: p.textSecondary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                        const SizedBox(height: 12),
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 2.1,
                          children: QGramPalette.all.map((th) {
                            final selected = th.id == controller.themeId;
                            return InkWell(
                              onTap: () => controller.setTheme(th.id),
                              borderRadius: BorderRadius.circular(16),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  gradient: LinearGradient(
                                    colors: [th.bgBase, th.outgoingBubble.withValues(alpha: 0.7)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  border: Border.all(
                                    color: selected ? th.accentSecondary : p.border,
                                    width: selected ? 2.2 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(colors: [th.accent, th.accentSecondary]),
                                      ),
                                      child: selected ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        ar ? th.nameAr : th.name,
                                        style: TextStyle(color: th.textPrimary, fontWeight: FontWeight.w700, fontSize: 12.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),
                        SwitchListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          tileColor: p.bgSurface,
                          title: Text(ar ? 'خلفية الأورورا المتحركة' : 'Animated Aurora Wallpaper', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: Text(ar ? 'تدرجات ضوئية ناعمة ونقشة تلجرام الهندسية' : 'Soft floating gradients & micro-pattern lattice', style: TextStyle(color: p.textSecondary, fontSize: 12)),
                          value: controller.animatedWallpaper,
                          activeColor: p.accentSecondary,
                          onChanged: (_) => controller.toggleWallpaper(),
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          tileColor: p.bgSurface,
                          title: Text(ar ? 'اللغة العربية (RTL)' : 'Arabic RTL Layout', style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: Text(ar ? 'تبديل فوري بين العربية RTL والإنجليزية LTR' : 'Instant switch between Arabic RTL & English LTR', style: TextStyle(color: p.textSecondary, fontSize: 12)),
                          value: controller.isArabic,
                          activeColor: p.accentSecondary,
                          onChanged: (_) => controller.toggleLanguage(),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: p.bgSurface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.border)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.circle, size: 10, color: controller.backendOnline ? const Color(0xFF10B981) : Colors.amberAccent),
                                  const SizedBox(width: 8),
                                  Text(
                                    controller.backendOnline
                                        ? (ar ? 'متصل بسيرفر Go 1.24 الحي' : 'Connected to live Go 1.24 backend')
                                        : (ar ? 'الوضع المحلي (مع تشفير Dart PQ)' : 'Local mode (pure-Dart PQ active)'),
                                    style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700, fontSize: 13),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'PTS: ${controller.pts}  •  SEQ: ${controller.seq}\nCrypto: Cloud MTProto + X25519 E2EE + ML-KEM-768 + ML-KEM-1024 Cascade',
                                style: TextStyle(fontFamily: 'monospace', color: p.textSecondary, fontSize: 11.5, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
