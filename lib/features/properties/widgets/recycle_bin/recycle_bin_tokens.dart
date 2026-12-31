import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Page-local tokens for Recycle Bin matching `recycle-bin.html`,
/// `assets/shell.css`, `assets/pages.css`, `assets/fixes.css`, and `assets/dark-fix.css`.
class RbTokens {
  RbTokens._();

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  // Brand / semantic accents
  static Color get green => AppShellTokens.emerald; // #047857 default
  static Color get green2 => AppShellTokens.emerald2; // #10B981 default
  static Color get greenDeep => AppShellTokens.emeraldDark; // #059669 default
  static Color get greenDeepLight => AppShellTokens.emerald;
  static Color get greenLine => AppShellTokens.emeraldLine; // #A7F3D0 default
  static Color get greenBg => AppShellTokens.emeraldBg; // #ECFDF5 default
  static Color get greenSoft => AppShellTokens.bannerBgLight;

  static const Color red = AppShellTokens.danger; // #DC2626
  static const Color redDeep = Color(0xFF991B1B);
  static const Color redText = Color(0xFFB91C1C);
  static const Color redLine = Color(0xFFFECACA);
  static const Color redBg = AppShellTokens.dangerBg; // #FEF2F2

  static const Color amber = Color(0xFFB45309); // .bdg.amber text
  static const Color amberIcon = AppShellTokens.amber; // #D97706
  static const Color amberLine = Color(0xFFFDE68A);
  static const Color amberBg = AppShellTokens.amberBg; // #FFFBEB

  static const Color violet = AppShellTokens.violetDark; // #7C3AED
  static const Color violetBg = AppShellTokens.violetBg; // #F5F3FF

  // Dark pill bulk bar colors (.pkf-bulk)
  static const Color bulkBg = Color(0xFF111827);
  static const Color bulkHover = Color(0xFF1F2937);
  static const Color bulkDivider = Color(0xFF374151);
  static const Color bulkRedFg = Color(0xFFFCA5A5);
  static const Color bulkRedHover = Color(0xFF7F1D1D);

  // Surface / text resolvers (reactive to BuildContext ThemeData)
  static Color panelBg(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkPopoverSurface : AppShellTokens.lightSurface;
  static Color pageBg(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkInputFill : AppShellTokens.lightBg;
  static Color soft(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkSoft : AppShellTokens.lightSoft;
  static Color line(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkPopoverBorder : AppShellTokens.lightLine;
  static Color ink(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkInk : AppShellTokens.lightInk;
  static Color ink2(BuildContext context) =>
      isDark(context) ? const Color(0xFFCBD5E1) : AppShellTokens.lightInk2;
  static Color muted(BuildContext context) =>
      isDark(context) ? AppShellTokens.darkMuted : AppShellTokens.lightMuted;
  static Color muted2(BuildContext context) =>
      isDark(context) ? const Color(0xFF64748B) : AppShellTokens.lightMuted2;

  static Color greenBgOf(BuildContext context) =>
      isDark(context) ? AppShellTokens.emeraldBgDark2 : greenBg;
  static Color greenSoftOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF0E2C23) : greenSoft;
  static Color greenLineOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF1F6B4F) : greenLine;
  static Color greenTextOf(BuildContext context) =>
      isDark(context) ? AppShellTokens.emeraldLightText : green;
  static Color greenDeepOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFA7F3D0) : greenDeepLight;

  static Color redBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF3A1D1D) : redBg;
  static Color redLineOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF7F1D1D) : redLine;
  static Color redTextOf(BuildContext context) =>
      isDark(context) ? AppShellTokens.dangerLightText : red;
  static Color redSoftBadgeBg(BuildContext context) =>
      isDark(context) ? const Color(0xFF3A1D1D) : const Color(0xFFFEF2F2);

  static Color amberBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF2E2A22) : amberBg;
  static Color amberLineOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF5A4A22) : amberLine;
  static Color amberTextOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFFBBF24) : amber;

  static Color violetBgOf(BuildContext context) =>
      isDark(context) ? const Color(0xFF221F45) : violetBg;
  static Color violetTextOf(BuildContext context) =>
      isDark(context) ? const Color(0xFFC4B5FD) : violet;

  /// Canonical Inter text style (delegates to [AppShellTokens.inter] so tests skip runtime font downloads).
  static TextStyle text({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
    bool mono = false,
  }) {
    final base = AppShellTokens.inter(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
    if (!mono) return base;
    return base.copyWith(
      fontFamily: 'Consolas',
      fontFamilyFallback: const ['ui-monospace', 'SFMono-Regular', 'Menlo', 'monospace'],
    );
  }
}
