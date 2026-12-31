import 'package:flutter/material.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Design tokens for the Employees page matching `employees.html` / `pages.css`.
class EmTokens {
  EmTokens._();

  static const Color green = Color(0xFF047857);
  static const Color greenBright = Color(0xFF10B981);
  static const Color greenSoft = Color(0xFFF0FDF9);
  static const Color violet = Color(0xFF7C3AED);
  static const Color violetLight = Color(0xFFC4B5FD);
  static const Color violetBg = Color(0xFFF5F3FF);
  static const Color violetBgDark = Color(0xFF2B214D);
  static const Color red = Color(0xFFEF4444);
  static const Color redText = Color(0xFFDC2626);
  static const Color redTextDark = Color(0xFFFCA5A5);
  static const Color redBg = Color(0xFFFEF2F2);
  static const Color redBgDark = Color(0xFF3A1E2A);
  static const Color amber = Color(0xFFD97706);
  static const Color amberBg = Color(0xFFFFFBEB);
  static const Color amberBgDark = Color(0xFF3D2C10);
  static const Color amberLine = Color(0xFFFDE68A);
  static const Color amberLineDark = Color(0xFF78350F);
  static const Color amberInk = Color(0xFF92400E);
  static const Color amberInkDark = Color(0xFFFDE68A);
  static const Color amberDeep = Color(0xFF78350F);
  static const Color amberDeepDark = Color(0xFFFCD34D);
  static const Color gray = Color(0xFF6B7280);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color pageBg(BuildContext context) => isDark(context)
      ? AppShellTokens.darkSidebarBg
      : AppShellTokens.lightSurface;

  static Color panelBg(BuildContext context) =>
      AppShellTokens.surface(isDark(context));

  static Color ink(BuildContext context) =>
      AppShellTokens.textPrimary(isDark(context));

  static Color ink2(BuildContext context) =>
      AppShellTokens.textSecondary(isDark(context));

  static Color muted(BuildContext context) =>
      AppShellTokens.textMuted(isDark(context));

  static Color line(BuildContext context) =>
      AppShellTokens.border(isDark(context));

  static Color soft(BuildContext context) =>
      AppShellTokens.softBg(isDark(context));

  static Color rowHoverBg(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkSoft : const Color(0xFFFAFAFA);

  static Color rowSelectedBg(BuildContext context) =>
      isDark(context) ? AppShellTokens.emeraldBgDark : greenSoft;

  static Color headerRowBg(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkSoft : AppShellTokens.lightBg;

  static Color roleColor(String role, {bool dark = false}) {
    switch (role.toLowerCase()) {
      case 'sales':
        return dark ? AppShellTokens.emeraldLightText : green;
      case 'telecaller':
        return dark ? violetLight : violet;
      case 'admin':
      case 'super admin':
        return dark ? redTextDark : redText;
      default:
        return dark ? AppShellTokens.darkMuted : gray;
    }
  }

  static Color roleBg(String role, {bool dark = false}) {
    switch (role.toLowerCase()) {
      case 'sales':
        return dark ? AppShellTokens.emeraldBgDark : const Color(0xFFECFDF5);
      case 'telecaller':
        return dark ? violetBgDark : violetBg;
      case 'admin':
      case 'super admin':
        return dark ? redBgDark : redBg;
      default:
        return dark ? AppShellTokens.darkSoft : const Color(0xFFF3F4F6);
    }
  }
}
