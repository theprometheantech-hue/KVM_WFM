import 'package:flutter/material.dart';

class AppColors {
  // Brand Primary & Accents
  static const Color primary = Color(0xFF0F3A66);       // Deep Enterprise Navy Blue
  static const Color primaryLight = Color(0xFF1E5692);  // Electric Royal Blue
  static const Color primaryDark = Color(0xFF09233F);   // Darkest Navy
  static const Color accent = Color(0xFF0284C7);        // Cyan Accent
  static const Color accentCyan = Color(0xFF38BDF8);    // Electric Neon Cyan (Dark Highlight)

  // Semantics & Status
  static const Color success = Color(0xFF16A34A);       // Emerald Green
  static const Color darkSuccess = Color(0xFF34D399);   // Neon Mint
  static const Color warning = Color(0xFFEA580C);       // Amber / Orange
  static const Color darkWarning = Color(0xFFFBBF24);   // Luminous Amber
  static const Color error = Color(0xFFDC2626);         // Bright Red
  static const Color darkError = Color(0xFFF87171);     // Coral Red
  static const Color info = Color(0xFF2563EB);          // Information Blue

  // Light Neutrals & Backgrounds
  static const Color background = Color(0xFFF4F7FB);    // Crisp Frost Slate
  static const Color surface = Colors.white;            // Pure Card Surface
  static const Color surfaceVariant = Color(0xFFF1F5F9);// Subtle Fill / Header
  static const Color textPrimary = Color(0xFF0F172A);   // Slate 900
  static const Color textSecondary = Color(0xFF64748B); // Slate 500
  static const Color border = Color(0xFFE2E8F0);        // Slate 200
  static const Color divider = Color(0xFFCBD5E1);       // Slate 300

  // Obsidian Dark Mode Tokens
  static const Color darkBackground = Color(0xFF090E1A);     // Deep Obsidian Command Canvas
  static const Color darkSurface = Color(0xFF111827);        // Slate Obsidian Surface
  static const Color darkCard = Color(0xFF172136);           // Elevated Glass Card
  static const Color darkSurfaceVariant = Color(0xFF1E293B); // Input / Chip Surface
  static const Color darkTextPrimary = Color(0xFFF1F5F9);    // Crisp Moonlight White
  static const Color darkTextSecondary = Color(0xFF94A3B8);  // Muted Ice Gray
  static const Color darkBorder = Color(0xFF2A3954);         // Subtle Slate-Glow Hairline
}

/// Clean adaptive theme helpers so widgets look crisp in both Light & Dark modes.
extension AdaptiveThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get scaffoldBg => isDark ? AppColors.darkBackground : AppColors.background;
  Color get cardBg => isDark ? AppColors.darkCard : AppColors.surface;
  Color get surfaceVariantBg => isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant;
  Color get borderColor => isDark ? AppColors.darkBorder : AppColors.border;
  Color get primaryText => isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
  Color get secondaryText => isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
  Color get brandAccent => isDark ? AppColors.accentCyan : AppColors.primary;

  Color softTint(Color base, {double lightAlpha = 0.08, double darkAlpha = 0.16}) =>
      base.withOpacity(isDark ? darkAlpha : lightAlpha);
}
