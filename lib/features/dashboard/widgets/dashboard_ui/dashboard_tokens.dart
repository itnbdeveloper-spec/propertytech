import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_colors.dart';

/// Page-local emerald tokens for Dashboard New_UI (`index.html`).
class DashTokens {
  DashTokens._();

  static const Color green = Color(0xFF047857);
  static const Color green2 = Color(0xFF10B981);
  static const Color greenBg = Color(0xFFECFDF5);
  static const Color greenLine = Color(0xFFA7F3D0);

  static const Color blue = Color(0xFF1D4ED8);
  static const Color blue2 = Color(0xFF2563EB);
  static const Color blueBg = Color(0xFFEFF6FF);

  static const Color amber = Color(0xFFD97706);
  static const Color amberBg = Color(0xFFFFFBEB);
  static const Color amberLine = Color(0xFFFDE68A);

  static const Color violet = Color(0xFF7C3AED);
  static const Color violetBg = Color(0xFFF5F3FF);
  static const Color violetLine = Color(0xFFDDD6FE);

  static const Color cyan = Color(0xFF06B6D4);
  static const Color indigo = Color(0xFF6366F1);
  static const Color red = Color(0xFFEF4444);
  static const Color redBg = Color(0xFFFEF2F2);

  static Color panelBg(BuildContext context) => CRMColors.cardBgOf(context);
  static Color pageBg(BuildContext context) => CRMColors.backgroundOf(context);
  static Color ink(BuildContext context) => CRMColors.textOf(context);
  static Color ink2(BuildContext context) => CRMColors.textSecondaryOf(context);
  static Color muted(BuildContext context) => CRMColors.textMutedOf(context);
  static Color line(BuildContext context) => CRMColors.borderOf(context);
  static Color soft(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF1E2947) : const Color(0xFFF3F4F6);

  static Color greenOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF34D399) : green;
  static Color greenBgOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF123A35) : greenBg;
  static Color greenLineOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF1F6B4F) : greenLine;

  static Color blueOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF7AA7FF) : blue;
  static Color amberOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFFFBBF24) : amber;
  static Color violetOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFFB79CFF) : violet;

  static List<BoxShadow> cardShadow(BuildContext context, {bool hover = false}) {
    final dark = CRMColors.isDark;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? (hover ? 0.35 : 0.22) : (hover ? 0.08 : 0.03)),
        blurRadius: hover ? 14 : 8,
        offset: Offset(0, hover ? 6 : 2),
      ),
    ];
  }
}
