import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_shell_tokens.dart';

export '../employees_ui/employees_tokens.dart';

/// Colour tones used across the New_UI Employee detail page (employee.html).
enum EvTone { green, red, amber, violet, blue, cyan, gray }

/// Page-local extras for the New_UI Employee detail screen. Base palette and
/// surface helpers come from [EmTokens] (re-exported above).
class EvTokens {
  EvTokens._();

  static const Color blue = Color(0xFF2563EB);
  static const Color blueLight = Color(0xFF60A5FA);
  static const Color cyan = Color(0xFF0891B2);
  static const Color cyanLight = Color(0xFF22D3EE);
  static const Color greenHover = Color(0xFF065F46);

  /// Hover / transition duration shared by every interactive surface (150ms).
  static const Duration hover = Duration(milliseconds: 150);

  static const double radiusCard = 14;

  static Color tone(EvTone tone, {bool dark = false}) {
    switch (tone) {
      case EvTone.green:
        return dark ? AppShellTokens.emeraldLightText : const Color(0xFF047857);
      case EvTone.red:
        return dark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
      case EvTone.amber:
        return dark ? const Color(0xFFFCD34D) : const Color(0xFFD97706);
      case EvTone.violet:
        return dark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED);
      case EvTone.blue:
        return dark ? blueLight : blue;
      case EvTone.cyan:
        return dark ? cyanLight : cyan;
      case EvTone.gray:
        return dark ? AppShellTokens.darkMuted : const Color(0xFF6B7280);
    }
  }

  /// Soft tinted background for a tone (works in light and dark themes).
  static Color toneBg(EvTone tone, {double alpha = 0.12, bool dark = false}) =>
      EvTokens.tone(tone, dark: dark).withValues(alpha: dark ? 0.18 : alpha);

  static EvTone roleTone(String role) {
    switch (role.toLowerCase()) {
      case 'sales':
      case 'salesperson':
        return EvTone.green;
      case 'telecaller':
        return EvTone.violet;
      case 'admin':
      case 'super admin':
        return EvTone.red;
      default:
        return EvTone.gray;
    }
  }

  /// Typography helper matching `employee.html` Inter styles.
  static TextStyle text({
    required double size,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double letterSpacing = 0,
    double? height,
  }) {
    return AppShellTokens.inter(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height ?? 1.3,
    );
  }
}
