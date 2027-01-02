import 'package:flutter/material.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Design tokens for the Properties screen matching `properties.html`, `pages.css`,
/// `fixes.css`, `share.css`, and `dark-fix.css`.
class PvTokens {
  PvTokens._();

  static const Color green = Color(0xFF047857);
  static const Color greenBright = Color(0xFF10B981);
  static const Color greenSoft = Color(0xFFF0FDF9);
  static const Color greenBorder = Color(0xFF34D399);
  static const Color greenTintBorder = Color(0xFFA7F3D0);
  static const Color greenBadgeBg = Color(0xFFECFDF5);
  static const Color greenBadgeDark = Color(0x2410B981);

  static const Color blue = Color(0xFF2563EB);
  static const Color blueDark = Color(0xFF1D4ED8);
  static const Color blueBg = Color(0xFFEFF6FF);
  static const Color blueBorder = Color(0xFFBFDBFE);
  static const Color blueBgDark = Color(0xFF1E3254);

  static const Color amber = Color(0xFFD97706);
  static const Color amberInk = Color(0xFFB45309);
  static const Color amberBg = Color(0xFFFFFBEB);
  static const Color amberBorder = Color(0xFFFDE68A);
  static const Color amberBgDark = Color(0xFF3D2C10);

  static const Color red = Color(0xFFDC2626);
  static const Color rose = Color(0xFFE11D48);
  static const Color redBg = Color(0xFFFEF2F2);
  static const Color redBorder = Color(0xFFFECACA);
  static const Color redBgDark = Color(0xFF3A1E2A);

  static const Color violet = Color(0xFF7C3AED);
  static const Color violetBg = Color(0xFFF5F3FF);
  static const Color violetBgDark = Color(0xFF2B214D);

  static const Color gray = Color(0xFF6B7280);
  static const Color grayInk = Color(0xFF374151);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color pageBg(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkSidebarBg : const Color(0xFFF9FAFB);

  static Color panelBg(BuildContext context) =>
      AppShellTokens.surface(isDark(context));

  static Color softBg(BuildContext context) =>
      AppShellTokens.softBg(isDark(context));

  static Color subCardBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF131B30) : const Color(0xFFFCFCFD);

  static Color line(BuildContext context) =>
      AppShellTokens.border(isDark(context));

  static Color ink(BuildContext context) =>
      AppShellTokens.textPrimary(isDark(context));

  static Color ink2(BuildContext context) =>
      AppShellTokens.textSecondary(isDark(context));

  static Color muted(BuildContext context) =>
      AppShellTokens.textMuted(isDark(context));

  static Color selectedCardBg(BuildContext context) =>
      isDark(context) ? const Color(0x1E10B981) : greenSoft;

  static Color emeraldPillBg(BuildContext context) =>
      isDark(context) ? greenBadgeDark : greenBadgeBg;

  static Color emeraldPillBorder(BuildContext context) =>
      isDark(context) ? const Color(0x5534D399) : greenTintBorder;

  static Color emeraldPillText(BuildContext context) =>
      isDark(context) ? AppShellTokens.emeraldLightText : green;

  /// Status palette matching `.st-avail`, `.st-hold`, `.st-sold`, `.st-draft`, `.pv-stpill`.
  static ({Color bg, Color fg, Color border, Color dot}) statusColors(
    BuildContext context,
    String statusName, {
    bool isAvailable = false,
  }) {
    final dark = isDark(context);
    final norm = statusName.trim().toLowerCase();

    if (isAvailable || norm == 'available') {
      return (
        bg: dark ? const Color(0x2610B981) : const Color(0xFFECFDF5),
        fg: dark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
        border: dark ? const Color(0x5534D399) : const Color(0xFFA7F3D0),
        dot: const Color(0xFF10B981),
      );
    }
    if (norm.contains('rented') || norm.contains('sold') || norm.contains('occupied')) {
      return (
        bg: dark ? const Color(0x26EF4444) : const Color(0xFFFEF2F2),
        fg: dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
        border: dark ? const Color(0x55F87171) : const Color(0xFFFECACA),
        dot: const Color(0xFFEF4444),
      );
    }
    if (norm.contains('to be') || norm.contains('upcoming') || norm.contains('hold')) {
      return (
        bg: dark ? const Color(0x26F59E0B) : const Color(0xFFFFFBEB),
        fg: dark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
        border: dark ? const Color(0x55FBBF24) : const Color(0xFFFDE68A),
        dot: const Color(0xFFF59E0B),
      );
    }
    return (
      bg: dark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
      fg: dark ? const Color(0xFF94A3B8) : const Color(0xFF4B5563),
      border: dark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
      dot: const Color(0xFF9CA3AF),
    );
  }
}
