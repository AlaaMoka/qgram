import 'package:flutter/material.dart';

/// Four curated Telegram-inspired visual themes including dark aurora glass and crisp daylight.
enum QGramThemeId { obsidianAurora, midnightGlass, cyberQuantum, pearlLight }

class QGramPalette {
  final QGramThemeId id;
  final String name;
  final String nameAr;
  final bool isDark;
  final Color bgBase;
  final Color bgSidebar;
  final Color bgSurface;
  final Color bgGlass;
  final Color bgInput;
  final Color border;
  final Color accent;
  final Color accentSecondary;
  final Color outgoingBubble;
  final Color outgoingBubbleEnd;
  final Color incomingBubble;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color unreadBadge;
  final Color online;
  final Color danger;
  final List<Color> auroraColors;

  const QGramPalette({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.isDark,
    required this.bgBase,
    required this.bgSidebar,
    required this.bgSurface,
    required this.bgGlass,
    required this.bgInput,
    required this.border,
    required this.accent,
    required this.accentSecondary,
    required this.outgoingBubble,
    required this.outgoingBubbleEnd,
    required this.incomingBubble,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.unreadBadge,
    required this.online,
    required this.danger,
    required this.auroraColors,
  });

  static const obsidianAurora = QGramPalette(
    id: QGramThemeId.obsidianAurora,
    name: 'Obsidian Aurora',
    nameAr: 'أوبسيديان أورورا',
    isDark: true,
    bgBase: Color(0xFF070B14),
    bgSidebar: Color(0xFF0C1220),
    bgSurface: Color(0xFF131C30),
    bgGlass: Color(0xB811192C),
    bgInput: Color(0xFF172238),
    border: Color(0x1EFFFFFF),
    accent: Color(0xFF6366F1),
    accentSecondary: Color(0xFF22D3EE),
    outgoingBubble: Color(0xFF4F46E5),
    outgoingBubbleEnd: Color(0xFF7C3AED),
    incomingBubble: Color(0xFF162036),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
    unreadBadge: Color(0xFF38BDF8),
    online: Color(0xFF10B981),
    danger: Color(0xFFF43F5E),
    auroraColors: [Color(0xFF4F46E5), Color(0xFF06B6D4), Color(0xFFEC4899)],
  );

  static const midnightGlass = QGramPalette(
    id: QGramThemeId.midnightGlass,
    name: 'Midnight Glass',
    nameAr: 'زجاج منتصف الليل',
    isDark: true,
    bgBase: Color(0xFF0E1621),
    bgSidebar: Color(0xFF14202E),
    bgSurface: Color(0xFF17212B),
    bgGlass: Color(0xCC17212B),
    bgInput: Color(0xFF202E3D),
    border: Color(0x1AFFFFFF),
    accent: Color(0xFF2AABEE),
    accentSecondary: Color(0xFF5288C1),
    outgoingBubble: Color(0xFF2B5278),
    outgoingBubbleEnd: Color(0xFF266294),
    incomingBubble: Color(0xFF182533),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFF8CA2B8),
    textMuted: Color(0xFF63788E),
    unreadBadge: Color(0xFF2AABEE),
    online: Color(0xFF4ADE80),
    danger: Color(0xFFFB7185),
    auroraColors: [Color(0xFF1D4ED8), Color(0xFF0EA5E9), Color(0xFF0D9488)],
  );

  static const cyberQuantum = QGramPalette(
    id: QGramThemeId.cyberQuantum,
    name: 'Cyber Quantum',
    nameAr: 'سايبر كوانتم',
    isDark: true,
    bgBase: Color(0xFF05080D),
    bgSidebar: Color(0xFF0A1019),
    bgSurface: Color(0xFF101926),
    bgGlass: Color(0xC20B121D),
    bgInput: Color(0xFF131F30),
    border: Color(0x2800F5D4),
    accent: Color(0xFF00F5D4),
    accentSecondary: Color(0xFFF15BB5),
    outgoingBubble: Color(0xFF006D77),
    outgoingBubbleEnd: Color(0xFF3A0CA3),
    incomingBubble: Color(0xFF111C2D),
    textPrimary: Color(0xFFECFEFF),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF5F748A),
    unreadBadge: Color(0xFFF15BB5),
    online: Color(0xFF00F5D4),
    danger: Color(0xFFFF4D6D),
    auroraColors: [Color(0xFF00F5D4), Color(0xFF7209B7), Color(0xFFF15BB5)],
  );

  static const pearlLight = QGramPalette(
    id: QGramThemeId.pearlLight,
    name: 'Pearl Day',
    nameAr: 'لؤلؤي نهاري',
    isDark: false,
    bgBase: Color(0xFFEEF3F9),
    bgSidebar: Color(0xFFFFFFFF),
    bgSurface: Color(0xFFF8FAFC),
    bgGlass: Color(0xDDF8FAFC),
    bgInput: Color(0xFFEBF0F6),
    border: Color(0x160F172A),
    accent: Color(0xFF2563EB),
    accentSecondary: Color(0xFF7C3AED),
    outgoingBubble: Color(0xFF2563EB),
    outgoingBubbleEnd: Color(0xFF4F46E5),
    incomingBubble: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF94A3B8),
    unreadBadge: Color(0xFF2563EB),
    online: Color(0xFF059669),
    danger: Color(0xFFE11D48),
    auroraColors: [Color(0xFF93C5FD), Color(0xFFC4B5FD), Color(0xFFA7F3D0)],
  );

  static const all = [obsidianAurora, midnightGlass, cyberQuantum, pearlLight];

  static QGramPalette byId(QGramThemeId id) =>
      all.firstWhere((p) => p.id == id, orElse: () => obsidianAurora);

  ThemeData toThemeData() {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bgBase,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
        surface: bgSurface,
        primary: accent,
        secondary: accentSecondary,
      ),
      dividerColor: border,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: bgSurface,
        contentTextStyle: TextStyle(color: textPrimary, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

Color hexToColor(String hex, {Color fallback = const Color(0xFF6366F1)}) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    return Color(int.tryParse('FF$clean', radix: 16) ?? fallback.toARGB32());
  }
  if (clean.length == 8) {
    return Color(int.tryParse(clean, radix: 16) ?? fallback.toARGB32());
  }
  return fallback;
}
