import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Sidebar brand header (`.brand` + `.brand-logo` + `.brand-name`).
///
/// Renders the `40x40` rounded NB mark and `'Propkart CRM'` immediately to its
/// right when expanded, or the centered mark alone when collapsed.
class SidebarBrandHeader extends StatelessWidget {
  final bool isCollapsed;
  final VoidCallback? onTap;

  const SidebarBrandHeader({
    super.key,
    this.isCollapsed = false,
    this.onTap,
  });

  static const String brandTitle = 'Propkart CRM';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logoSize = AppShellTokens.sidebarBrandLogoSize;

    final logo = Container(
      width: logoSize,
      height: logoSize,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(10),
        border: isDark
            ? Border.all(
                color: AppShellTokens.darkPopoverBorder.withValues(alpha: 0.7),
                width: 1,
              )
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Image.asset(
          'assets/branding/brand_mark.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, _, _) => Text(
            'NB',
            style: AppShellTokens.inter(
              color: const Color(0xFFFACC15),
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ),
    );

    final content = isCollapsed
        ? Center(child: logo)
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                logo,
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    brandTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: AppShellTokens.textPrimary(isDark),
                    ),
                  ),
                ),
              ],
            ),
          );

    return Tooltip(
      message: isCollapsed ? brandTitle : '',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap ?? () => GoRouter.maybeOf(context)?.go('/dashboard'),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: content,
          ),
        ),
      ),
    );
  }
}
