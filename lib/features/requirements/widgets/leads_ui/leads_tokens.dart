import 'package:flutter/material.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Design tokens for the Leads screen matching `leads.html#leads` and `pages.css`.
class LeadsTokens {
  LeadsTokens._();

  static const Color green = Color(0xFF047857);
  static const Color greenBright = Color(0xFF10B981);
  static const Color greenSoft = Color(0xFFF0FDF9);
  static const Color greenBorder = Color(0xFF34D399);
  static const Color greenTintBorder = Color(0xFFA7F3D0);
  static const Color greenBadgeBg = Color(0xFFECFDF5);

  static const Color blue = Color(0xFF2563EB);
  static const Color blueDark = Color(0xFF1D4ED8);
  static const Color blueTextDark = Color(0xFF1E3A8A);
  static const Color blueBg = Color(0xFFEFF6FF);
  static const Color blueBorder = Color(0xFFBFDBFE);

  static const Color violet = Color(0xFF7C3AED);
  static const Color violetBg = Color(0xFFF5F3FF);
  static const Color violetBgDark = Color(0xFF2B214D);
  static const Color violetLight = Color(0xFFC4B5FD);

  static const Color amber = Color(0xFFD97706);
  static const Color amberInk = Color(0xFFB45309);
  static const Color amberBg = Color(0xFFFFFBEB);
  static const Color amberBorder = Color(0xFFFDE68A);
  static const Color amberBgDark = Color(0xFF3D2C10);

  static const Color red = Color(0xFFDC2626);
  static const Color redBg = Color(0xFFFEF2F2);
  static const Color redBorder = Color(0xFFFECACA);
  static const Color redBgDark = Color(0xFF3A1E2A);

  static const Color gray = Color(0xFF6B7280);
  static const Color grayInk = Color(0xFF374151);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color pageBg(BuildContext context) => isDark(context)
      ? AppShellTokens.darkSidebarBg
      : const Color(0xFFF9FAFB);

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
      isDark(context) ? const Color(0x2410B981) : greenBadgeBg;

  static Color emeraldPillBorder(BuildContext context) =>
      isDark(context) ? const Color(0x5534D399) : greenTintBorder;

  static Color emeraldPillText(BuildContext context) =>
      isDark(context) ? AppShellTokens.emeraldLightText : green;

  /// Deterministic avatar palette matching `.av` colors in `leads.html`.
  static Color avatarBg(String seed, {bool dark = false}) {
    const lightColors = <Color>[
      Color(0xFFFEF3C7), // y
      Color(0xFFDBEAFE), // bl
      Color(0xFFD1FAE5), // g
      Color(0xFFFEE2E2), // r
      Color(0xFFEDE9FE), // p
    ];
    const darkColors = <Color>[
      Color(0xFF3D2C10),
      Color(0xFF1E3254),
      Color(0xFF13382B),
      Color(0xFF3D1D24),
      Color(0xFF2B214D),
    ];
    final idx = seed.codeUnits.fold<int>(0, (a, b) => a + b) % 5;
    return dark ? darkColors[idx] : lightColors[idx];
  }

  static Color avatarFg(String seed, {bool dark = false}) {
    const lightFg = <Color>[
      Color(0xFF92400E),
      Color(0xFF1D4ED8),
      Color(0xFF047857),
      Color(0xFFB91C1C),
      Color(0xFF6D28D9),
    ];
    const darkFg = <Color>[
      Color(0xFFFCD34D),
      Color(0xFF93C5FD),
      Color(0xFF34D399),
      Color(0xFFFCA5A5),
      Color(0xFFC4B5FD),
    ];
    final idx = seed.codeUnits.fold<int>(0, (a, b) => a + b) % 5;
    return dark ? darkFg[idx] : lightFg[idx];
  }

  static ({Color bg, Color fg, Color border}) sourceColors(
    String source, {
    bool dark = false,
  }) {
    final upper = source.trim().toUpperCase();
    if (upper.contains('META') || upper.contains('FB') || upper.contains('IG')) {
      return (
        bg: dark ? const Color(0xFF1A2D52) : const Color(0xFFEFF6FF),
        fg: dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
        border: dark ? const Color(0xFF2B4B80) : const Color(0xFFBFDBFE),
      );
    }
    if (upper.contains('HOUSING')) {
      return (
        bg: dark ? violetBgDark : violetBg,
        fg: dark ? violetLight : const Color(0xFF6D28D9),
        border: dark ? const Color(0xFF4C3A85) : const Color(0xFFDDD6FE),
      );
    }
    if (upper.contains('WEBHOOK')) {
      return (
        bg: dark ? const Color(0xFF10343D) : const Color(0xFFECFEFF),
        fg: dark ? const Color(0xFF67E8F9) : const Color(0xFF0E7490),
        border: dark ? const Color(0xFF155E75) : const Color(0xFFA5F3FC),
      );
    }
    if (upper.contains('MANUAL')) {
      return (
        bg: dark ? amberBgDark : amberBg,
        fg: dark ? const Color(0xFFFCD34D) : amberInk,
        border: dark ? const Color(0xFF78350F) : amberBorder,
      );
    }
    return (
      bg: dark ? AppShellTokens.darkSoft : const Color(0xFFF3F4F6),
      fg: dark ? AppShellTokens.darkMuted : grayInk,
      border: dark ? AppShellTokens.darkPopoverBorder : const Color(0xFFE5E7EB),
    );
  }
}
