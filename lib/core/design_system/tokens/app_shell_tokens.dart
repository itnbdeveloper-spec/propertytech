import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme_manager.dart';

/// Design tokens for the PropKart App Shell and Top Header.
///
/// Mirrors the PropKart CRM UI tokens in both light and dark (`pk-dark`) modes
/// so header and shell widgets share one consistent source of truth.
class AppShellTokens {
  AppShellTokens._();

  // ── Layout Dimensions ───────────────────────────────────────
  static const double topBarHeight = 64.0;
  static const double mobileTopBarHeight = 56.0;
  static const double topBarHorizontalPadding = 24.0;
  static const double topBarMobileHorizontalPadding = 8.0;
  static const double topBarGap = 16.0;
  static const double topActionsGap = 10.0;

  static const double aiSearchMaxWidth = 760.0;
  static const double aiSearchHeight = 40.0;
  static const double aiSearchDenseHeight = 38.0;
  static const double aiSearchRadius = 12.0;

  static const double headerButtonSize = 38.0;
  static const double headerButtonRadius = 10.0;
  static const double headerDividerHeight = 28.0;
  static const double badgeMinSize = 17.0;

  static const double createMenuWidth = 280.0;
  static const double profileMenuWidth = 300.0;
  static const double shortcutsDialogWidth = 380.0;

  // ── Sidebar Dimensions ──────────────────────────────────────
  static const double sidebarExpandedWidth = 240.0;
  static const double sidebarCollapsedWidth = 70.0;
  static const double sidebarMinWidth = 200.0;
  static const double sidebarMaxWidth = 380.0;
  static const double sidebarNavItemHeight = 40.0;
  static const double sidebarSubNavItemHeight = 36.0;
  static const double sidebarNavGap = 8.0;
  static const double sidebarIconSize = 19.0;
  static const double sidebarSubIconSize = 18.0;
  static const double sidebarBrandLogoSize = 40.0;

  // ── Light Palette ───────────────────────────────────────────
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBg = Color(0xFFF9FAFB);
  static const Color lightSoft = Color(0xFFF3F4F6);
  static const Color lightLine = Color(0xFFE5E7EB);
  static const Color lightHoverBorder = Color(0xFFD1D5DB);
  static const Color lightInk = Color(0xFF111827);
  static const Color lightInk2 = Color(0xFF374151);
  static const Color lightMuted = Color(0xFF6B7280);
  static const Color lightMuted2 = Color(0xFF9CA3AF);

  // ── Dark Palette (pk-dark) ──────────────────────────────────
  static const Color darkTopbarGlass = Color(0xD110172B); // rgba(16,23,43,.82)
  static const Color darkSidebarBg = Color(0xFF0D1426); // html.pk-dark .sidebar
  static const Color darkTopbarBorder = Color(0xFF1C2644);
  static const Color darkPopoverSurface = Color(0xFF1A2440);
  static const Color darkPopoverBorder = Color(0xFF2E3B5E);
  static const Color darkInputFill = Color(0xFF0F1629);
  static const Color darkSoft = Color(0xFF18213B);
  static const Color darkInk = Color(0xFFE6EAF3);
  static const Color darkMuted = Color(0xFF94A3B8);
  static const Color darkToggleOff = Color(0xFF334061);

  // ── Brand & Semantic Accents (Dynamic via ThemeManager) ────
  static Color get emerald => ThemeManager().currentTheme.primaryLight;
  static Color get emerald2 => ThemeManager().isDarkMode
      ? ThemeManager().currentTheme.brightDark
      : ThemeManager().currentTheme.brightLight;
  static Color get emeraldDark => ThemeManager().currentTheme.primaryHoverLight;
  static Color get emeraldLightText =>
      ThemeManager().currentTheme.primaryHoverDark;
  static Color get emeraldBg => ThemeManager().currentTheme.accentLight;
  static Color get emeraldBgDark => ThemeManager().currentTheme.accentDark;
  static Color get emeraldBgDark2 => ThemeManager().currentTheme.bannerBgDark;
  static Color get emeraldLine => ThemeManager().currentTheme.borderLineLight;
  static Color get emeraldAvatarBg =>
      ThemeManager().currentTheme.avatarBgLight;
  static Color get bannerBgLight => ThemeManager().currentTheme.bannerBgLight;
  static Color get bannerBorderDark =>
      ThemeManager().currentTheme.borderLineDark;
  static Color get emeraldButtonHover =>
      ThemeManager().currentTheme.primaryHoverLight;
  static const Color tealBg = Color(0xFFF0FDFA);

  static const Color sky = Color(0xFF0EA5E9);
  static const Color skyLight = Color(0xFFBAE6FD);
  static const Color skyBg = Color(0xFFEFF6FF);
  static const Color skyDark = Color(0xFF0284C7);
  static const Color blue = Color(0xFF1D4ED8);

  static const Color violet = Color(0xFF8B5CF6);
  static const Color violetLight = Color(0xFFDDD6FE);
  static const Color violetBg = Color(0xFFF5F3FF);
  static const Color violetDark = Color(0xFF7C3AED);

  static const Color amber = Color(0xFFB45309);
  static const Color amberBg = Color(0xFFFFFBEB);

  static const Color badgeRed = Color(0xFFEF4444);
  static const Color badgeGreen = Color(0xFF10B981);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color dangerBgDark = Color(0xFF3A1E2A);
  static const Color dangerLightText = Color(0xFFFCA5A5);

  // ── Gradients ───────────────────────────────────────────────
  static List<Color> get aiIdleBorderColors => [
        emeraldLine,
        skyLight,
        violetLight,
      ];

  static List<Color> get aiFocusBorderColors => [
        emerald2,
        sky,
        violet,
        emerald2,
      ];

  static List<Color> get aiChipLightBg => [
        emeraldBg,
        skyBg,
        violetBg,
      ];

  static List<Color> get aiChipTextColors => [
        emerald,
        skyDark,
        violetDark,
      ];

  static List<Color> get aiSparkleColors => [
        emerald2,
        sky,
        violet,
      ];

  static List<Color> get createButtonGradient => [
        emerald2,
        emeraldDark,
      ];

  // ── Adaptive Helpers ────────────────────────────────────────
  static Color surface(bool isDark) =>
      isDark ? darkPopoverSurface : lightSurface;

  static Color topbarBg(bool isDark) =>
      isDark ? darkTopbarGlass : lightSurface;

  static Color topbarBorder(bool isDark) =>
      isDark ? darkTopbarBorder : lightLine;

  static Color border(bool isDark) =>
      isDark ? darkPopoverBorder : lightLine;

  static Color hoverBg(bool isDark) => isDark ? darkSoft : lightBg;

  static Color softBg(bool isDark) => isDark ? darkSoft : lightSoft;

  static Color textPrimary(bool isDark) => isDark ? darkInk : lightInk;

  static Color textSecondary(bool isDark) => isDark ? darkMuted : lightInk2;

  static Color textMuted(bool isDark) => isDark ? darkMuted : lightMuted;

  static List<BoxShadow> popoverShadow(bool isDark) => [
        BoxShadow(
          color: isDark
              ? Colors.black.withValues(alpha: 0.70)
              : lightInk.withValues(alpha: 0.25),
          blurRadius: isDark ? 60 : 50,
          spreadRadius: isDark ? -16 : -12,
          offset: Offset(0, isDark ? 24 : 20),
        ),
        if (isDark)
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.05),
            blurRadius: 0,
            spreadRadius: 0,
            offset: const Offset(0, 1),
          ),
      ];

  /// True when running under `flutter test` where runtime Google Font network
  /// fetching should be skipped.
  static bool get isTestEnvironment => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  /// Returns `Inter` [TextStyle] with explicit weight loading (`400..800`) in
  /// runtime builds while avoiding network font fetches under `flutter test`.
  static TextStyle inter({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    if (isTestEnvironment) {
      return TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
        height: height,
      );
    }
    return GoogleFonts.inter(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  /// Applies `Inter` typography (both [ThemeData.textTheme] and
  /// [DefaultTextStyle]) to header & sidebar subtrees without triggering
  /// runtime font fetches under `flutter test`.
  static Widget applyHeaderTypography(BuildContext context, Widget child) {
    if (isTestEnvironment) return child;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: GoogleFonts.interTextTheme(theme.textTheme),
      ),
      child: DefaultTextStyle.merge(
        style: GoogleFonts.inter(),
        child: child,
      ),
    );
  }
}
