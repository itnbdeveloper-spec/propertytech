import 'package:flutter/material.dart';

/// Configuration definition for an application UI theme preset.
class AppThemePreset {
  final String id;
  final String name;
  final String description;
  final bool isDefault;

  // Primary brand colors
  final Color primaryLight;
  final Color primaryDark;
  final Color primaryHoverLight;
  final Color primaryHoverDark;
  final Color brightLight;
  final Color brightDark;

  // Accent / surface / banner tint colors
  final Color accentLight;
  final Color accentDark;
  final Color bannerBgLight;
  final Color bannerBgDark;
  final Color borderLineLight;
  final Color borderLineDark;
  final Color avatarBgLight;

  // Secondary surface/fill colors
  final Color secondaryLight;
  final Color secondaryDark;

  // Visual preview color swatches for theme cards in Settings
  final List<Color> previewColors;

  const AppThemePreset({
    required this.id,
    required this.name,
    required this.description,
    this.isDefault = false,
    required this.primaryLight,
    required this.primaryDark,
    required this.primaryHoverLight,
    required this.primaryHoverDark,
    Color? brightLight,
    Color? brightDark,
    required this.accentLight,
    required this.accentDark,
    Color? bannerBgLight,
    Color? bannerBgDark,
    Color? borderLineLight,
    Color? borderLineDark,
    Color? avatarBgLight,
    required this.secondaryLight,
    required this.secondaryDark,
    required this.previewColors,
  })  : brightLight = brightLight ?? primaryHoverLight,
        brightDark = brightDark ?? primaryDark,
        bannerBgLight = bannerBgLight ?? accentLight,
        bannerBgDark = bannerBgDark ?? accentDark,
        borderLineLight = borderLineLight ?? accentLight,
        borderLineDark = borderLineDark ?? accentDark,
        avatarBgLight = avatarBgLight ?? accentLight;
}

/// Registry of available theme presets in PropKart.
class AppThemePresets {
  /// Default PropKart Emerald Green theme.
  static const propkartGreen = AppThemePreset(
    id: 'modern_teal',
    name: 'PropKart green',
    description:
        'Signature PropKart emerald green with crisp white surfaces in Light mode and deep midnight contrast in Dark mode.',
    isDefault: true,
    primaryLight: Color(0xFF047857),
    primaryDark: Color(0xFF10B981),
    primaryHoverLight: Color(0xFF059669),
    primaryHoverDark: Color(0xFF34D399),
    brightLight: Color(0xFF10B981),
    brightDark: Color(0xFF10B981),
    accentLight: Color(0xFFECFDF5),
    accentDark: Color(0xFF123A35),
    bannerBgLight: Color(0xFFF0FDF9),
    bannerBgDark: Color(0xFF11302B),
    borderLineLight: Color(0xFFA7F3D0),
    borderLineDark: Color(0xFF1F6B4F),
    avatarBgLight: Color(0xFFD1FAE5),
    secondaryLight: Color(0xFFF7F9FC),
    secondaryDark: Color(0xFF1E293B),
    previewColors: [
      Color(0xFF047857),
      Color(0xFF10B981),
      Color(0xFFECFDF5),
      Color(0xFF11302B),
    ],
  );

  /// Backward-compatible alias for [propkartGreen].
  static const modernTeal = propkartGreen;

  /// Ocean Blue theme.
  static const oceanBlue = AppThemePreset(
    id: 'ocean_blue',
    name: 'Ocean blue',
    description:
        'Crisp sapphire blue navigation, header actions, and highlights tailored for high-clarity daytime and evening work.',
    isDefault: false,
    primaryLight: Color(0xFF1D4ED8),
    primaryDark: Color(0xFF2563EB),
    primaryHoverLight: Color(0xFF1E40AF),
    primaryHoverDark: Color(0xFF60A5FA),
    brightLight: Color(0xFF3B82F6),
    brightDark: Color(0xFF3B82F6),
    accentLight: Color(0xFFEFF6FF),
    accentDark: Color(0xFF172554),
    bannerBgLight: Color(0xFFF0F7FF),
    bannerBgDark: Color(0xFF111E42),
    borderLineLight: Color(0xFFBFDBFE),
    borderLineDark: Color(0xFF1E40AF),
    avatarBgLight: Color(0xFFDBEAFE),
    secondaryLight: Color(0xFFF7F9FC),
    secondaryDark: Color(0xFF1E293B),
    previewColors: [
      Color(0xFF1D4ED8),
      Color(0xFF3B82F6),
      Color(0xFFEFF6FF),
      Color(0xFF111E42),
    ],
  );

  /// Sunset Orange theme.
  static const sunset = AppThemePreset(
    id: 'sunset',
    name: 'Sunset',
    description:
        'Warm amber-orange energy across primary buttons, active tabs, and KPI badges with balanced light and dark surfaces.',
    isDefault: false,
    primaryLight: Color(0xFFEA580C),
    primaryDark: Color(0xFFEA580C),
    primaryHoverLight: Color(0xFFC2410C),
    primaryHoverDark: Color(0xFFFB923C),
    brightLight: Color(0xFFF97316),
    brightDark: Color(0xFFF97316),
    accentLight: Color(0xFFFFF7ED),
    accentDark: Color(0xFF3B1A0B),
    bannerBgLight: Color(0xFFFFF9F5),
    bannerBgDark: Color(0xFF2D1409),
    borderLineLight: Color(0xFFFED7AA),
    borderLineDark: Color(0xFF9A3412),
    avatarBgLight: Color(0xFFFFEDD5),
    secondaryLight: Color(0xFFFFFBF7),
    secondaryDark: Color(0xFF1E293B),
    previewColors: [
      Color(0xFFEA580C),
      Color(0xFFF97316),
      Color(0xFFFFF7ED),
      Color(0xFF2D1409),
    ],
  );

  /// Slate Charcoal theme.
  static const slate = AppThemePreset(
    id: 'slate',
    name: 'Slate',
    description:
        'Minimal executive slate neutral palette for distraction-free property & pipeline management in Light or Dark mode.',
    isDefault: false,
    primaryLight: Color(0xFF334155),
    primaryDark: Color(0xFF475569),
    primaryHoverLight: Color(0xFF1E293B),
    primaryHoverDark: Color(0xFFCBD5E1),
    brightLight: Color(0xFF475569),
    brightDark: Color(0xFF94A3B8),
    accentLight: Color(0xFFF1F5F9),
    accentDark: Color(0xFF1E293B),
    bannerBgLight: Color(0xFFF8FAFC),
    bannerBgDark: Color(0xFF162032),
    borderLineLight: Color(0xFFCBD5E1),
    borderLineDark: Color(0xFF334155),
    avatarBgLight: Color(0xFFE2E8F0),
    secondaryLight: Color(0xFFF8FAFC),
    secondaryDark: Color(0xFF1E293B),
    previewColors: [
      Color(0xFF334155),
      Color(0xFF64748B),
      Color(0xFFF1F5F9),
      Color(0xFF162032),
    ],
  );

  /// Default active theme
  static const defaultTheme = propkartGreen;

  /// List of all available themes registered in the app.
  static const List<AppThemePreset> all = [
    propkartGreen,
    oceanBlue,
    sunset,
    slate,
  ];

  /// Look up a preset by its unique ID, falling back to [defaultTheme].
  static AppThemePreset getById(String? id) {
    if (id == null || id.isEmpty || id == 'classic') return defaultTheme;
    return all.firstWhere(
      (theme) => theme.id == id,
      orElse: () => defaultTheme,
    );
  }
}
