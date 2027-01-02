import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import 'header_icons.dart';

/// Top-left sidebar toggle (`#sbToggle`) matching the PropKart header.
///
/// Highlights in soft emerald when the sidebar is collapsed so the user has a
/// clear visual cue to re-expand it.
class SidebarToggleButton extends StatefulWidget {
  final VoidCallback onPressed;
  final bool isCollapsed;
  final bool compact;

  const SidebarToggleButton({
    super.key,
    required this.onPressed,
    this.isCollapsed = false,
    this.compact = false,
  });

  @override
  State<SidebarToggleButton> createState() => _SidebarToggleButtonState();
}

class _SidebarToggleButtonState extends State<SidebarToggleButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tooltip = widget.isCollapsed ? 'Show sidebar' : 'Hide sidebar';
    final size = widget.compact ? 40.0 : AppShellTokens.headerButtonSize;

    final Color bg;
    final Color iconColor;
    if (widget.isCollapsed) {
      bg = isDark
          ? AppShellTokens.emerald2.withValues(alpha: 0.16)
          : AppShellTokens.emeraldBg;
      iconColor = isDark
          ? AppShellTokens.emeraldLightText
          : AppShellTokens.emerald;
    } else if (_hovered) {
      bg = AppShellTokens.softBg(isDark);
      iconColor = AppShellTokens.textPrimary(isDark);
    } else {
      bg = Colors.transparent;
      iconColor = AppShellTokens.textSecondary(isDark);
    }

    return Semantics(
      button: true,
      toggled: !widget.isCollapsed,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(
              AppShellTokens.headerButtonRadius,
            ),
            child: InkWell(
              onTap: widget.onPressed,
              borderRadius: BorderRadius.circular(
                AppShellTokens.headerButtonRadius,
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(
                    AppShellTokens.headerButtonRadius,
                  ),
                ),
                alignment: Alignment.center,
                child: HeaderHamburgerIcon(
                  size: widget.compact ? 22 : 20,
                  color: iconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
