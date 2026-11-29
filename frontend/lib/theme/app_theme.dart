import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Teal / Slate clinical palette (same hex values as the HTML prototype / Tailwind).
class AppColors {
  AppColors._();

  static const Color teal50 = Color(0xFFF0FDFA);
  static const Color teal100 = Color(0xFFCCFBF1);
  static const Color teal200 = Color(0xFF99F6E4);
  static const Color teal300 = Color(0xFF5EEAD4);
  static const Color teal400 = Color(0xFF2DD4BF);
  static const Color teal500 = Color(0xFF14B8A6);
  static const Color teal600 = Color(0xFF0D9488);
  static const Color teal700 = Color(0xFF0F766E);
  static const Color teal800 = Color(0xFF115E59);
  static const Color teal900 = Color(0xFF134E4A);
  static const Color teal950 = Color(0xFF042F2E);

  static const Color slate50 = Color(0xFFF8FAFC);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate300 = Color(0xFFCBD5E1);
  static const Color slate400 = Color(0xFF94A3B8);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate600 = Color(0xFF475569);
  static const Color slate700 = Color(0xFF334155);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate900 = Color(0xFF0F172A);
  static const Color slate950 = Color(0xFF020617);

  static const Color emerald300 = Color(0xFF6EE7B7);
  static const Color emerald400 = Color(0xFF34D399);
  static const Color emerald500 = Color(0xFF10B981);
  static const Color emerald600 = Color(0xFF059669);
  static const Color emerald700 = Color(0xFF047857);

  static const Color amber50 = Color(0xFFFFFBEB);
  static const Color amber100 = Color(0xFFFEF3C7);
  static const Color amber200 = Color(0xFFFDE68A);
  static const Color amber400 = Color(0xFFFBBF24);
  static const Color amber500 = Color(0xFFF59E0B);
  static const Color amber600 = Color(0xFFD97706);
  static const Color amber700 = Color(0xFFB45309);
  static const Color amber800 = Color(0xFF92400E);
  static const Color amber900 = Color(0xFF78350F);
  static const Color amber950 = Color(0xFF451A03);
  static const Color orange50 = Color(0xFFFFF7ED);

  static const Color rose50 = Color(0xFFFFF1F2);
  static const Color rose100 = Color(0xFFFFE4E6);
  static const Color rose200 = Color(0xFFFECDD3);
  static const Color rose600 = Color(0xFFE11D48);
  static const Color rose700 = Color(0xFFBE123C);
  static const Color rose800 = Color(0xFF9F1239);
  static const Color rose900 = Color(0xFF881337);
  static const Color rose950 = Color(0xFF4C0519);

  static const Color background = Color(0xFFF8FAFC);
}

extension ColorOpacity on Color {
  /// Version-safe opacity helper (avoids deprecated withOpacity).
  Color op(double opacity) => withAlpha((opacity.clamp(0.0, 1.0) * 255).round());
}

class AppText {
  AppText._();

  /// Plus Jakarta Sans - headings / display text.
  static TextStyle display({
    double size = 16,
    FontWeight weight = FontWeight.w800,
    Color color = AppColors.slate900,
    double? height,
  }) =>
      GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color, height: height);

  /// Inter - body text.
  static TextStyle body({
    double size = 12,
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.slate600,
    double? height,
    double? letterSpacing,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  /// Small uppercase label (e.g. section captions).
  static TextStyle caps({double size = 10, Color color = AppColors.slate400}) => GoogleFonts.inter(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: 0.8,
      );
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.light);
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.teal600,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.teal600,
      onPrimary: Colors.white,
      secondary: AppColors.emerald600,
      surface: Colors.white,
      error: AppColors.rose600,
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.slate800,
        displayColor: AppColors.slate900,
      ),
      splashFactory: InkRipple.splashFactory,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.slate200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.slate200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.teal500, width: 1.4),
        ),
        hintStyle: GoogleFonts.inter(fontSize: 12, color: AppColors.slate400),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.slate900,
        contentTextStyle: GoogleFonts.inter(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

/// Colours for the three triage levels: routine / prompt / urgent.
class UrgencyStyle {
  final Color background;
  final Color border;
  final Color iconBackground;
  final Color title;
  final Color text;
  final Color badgeBackground;
  final Color badgeText;
  final Color badgeBorder;
  final IconData icon;

  const UrgencyStyle({
    required this.background,
    required this.border,
    required this.iconBackground,
    required this.title,
    required this.text,
    required this.badgeBackground,
    required this.badgeText,
    required this.badgeBorder,
    required this.icon,
  });

  static UrgencyStyle of(String level) {
    switch (level) {
      case 'urgent':
        return const UrgencyStyle(
          background: AppColors.rose50,
          border: AppColors.rose200,
          iconBackground: AppColors.rose600,
          title: AppColors.rose950,
          text: AppColors.rose900,
          badgeBackground: AppColors.rose50,
          badgeText: AppColors.rose700,
          badgeBorder: AppColors.rose200,
          icon: Icons.priority_high_rounded,
        );
      case 'prompt':
        return const UrgencyStyle(
          background: AppColors.amber50,
          border: AppColors.amber200,
          iconBackground: AppColors.amber500,
          title: AppColors.amber950,
          text: AppColors.amber900,
          badgeBackground: AppColors.amber50,
          badgeText: AppColors.amber700,
          badgeBorder: AppColors.amber200,
          icon: Icons.medical_services_outlined,
        );
      default:
        return const UrgencyStyle(
          background: AppColors.teal50,
          border: AppColors.teal200,
          iconBackground: AppColors.teal600,
          title: AppColors.teal950,
          text: AppColors.teal900,
          badgeBackground: AppColors.teal50,
          badgeText: AppColors.teal700,
          badgeBorder: AppColors.teal200,
          icon: Icons.health_and_safety_outlined,
        );
    }
  }
}
