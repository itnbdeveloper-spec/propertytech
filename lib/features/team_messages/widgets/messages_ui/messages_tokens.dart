import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_colors.dart';

/// Page-local tokens for Messages New_UI (`messages.html`).
class MsgTokens {
  MsgTokens._();

  static const Color green = Color(0xFF047857);
  static const Color green2 = Color(0xFF10B981);
  static const Color greenBg = Color(0xFFECFDF5);
  static const Color greenLine = Color(0xFFA7F3D0);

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
}
