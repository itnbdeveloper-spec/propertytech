import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_colors.dart';

/// Shell-local emerald tokens for sidebar / topbar New_UI chrome (`index.html`).
class ShellTokens {
  ShellTokens._();

  static const Color green = Color(0xFF047857);
  static const Color green2 = Color(0xFF10B981);
  static const Color greenBg = Color(0xFFECFDF5);
  static const Color greenLine = Color(0xFFA7F3D0);

  static Color greenOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF34D399) : green;
  static Color greenBgOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF123A35) : greenBg;
  static Color greenLineOf(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF1F6B4F) : greenLine;
  static Color ink2(BuildContext context) => CRMColors.textSecondaryOf(context);
  static Color soft(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF1E2947) : const Color(0xFFF3F4F6);
  static Color line(BuildContext context) => CRMColors.borderOf(context);
  static Color sidebarBg(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF0D1426) : Colors.white;
  static Color topbarBg(BuildContext context) =>
      CRMColors.isDark ? const Color(0xFF131B32) : Colors.white;
}
