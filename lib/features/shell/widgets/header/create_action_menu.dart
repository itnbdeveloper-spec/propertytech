import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import 'header_popover_anchor.dart';

/// Emerald gradient split-pill "+ Create ⌄" button (`#ddCreate`) and its
/// 3-item anchored action menu.
class CreateActionMenu extends StatefulWidget {
  final HeaderMenuCoordinator? coordinator;
  final VoidCallback? onQuickAddOverride;

  const CreateActionMenu({
    super.key,
    this.coordinator,
    this.onQuickAddOverride,
  });

  @override
  State<CreateActionMenu> createState() => _CreateActionMenuState();
}

class _CreateActionMenuState extends State<CreateActionMenu> {
  bool _hovered = false;
  bool _pressed = false;

  void _navigateTo(BuildContext context, String route) {
    final router = GoRouter.maybeOf(context);
    router?.go(route);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onQuickAddOverride != null) {
      return _buildTriggerButton(
        context: context,
        isOpen: false,
        onTap: widget.onQuickAddOverride!,
      );
    }

    return HeaderPopoverAnchor(
      menuId: 'create',
      coordinator: widget.coordinator,
      targetAnchor: Alignment.bottomLeft,
      followerAnchor: Alignment.topLeft,
      offset: const Offset(0, 10),
      width: AppShellTokens.createMenuWidth,
      triggerBuilder: (context, isOpen, toggle) => _buildTriggerButton(
        context: context,
        isOpen: isOpen,
        onTap: toggle,
      ),
      popoverBuilder: (popoverContext, close) {
        final isDark = Theme.of(popoverContext).brightness == Brightness.dark;
        final stamp = DateTime.now().millisecondsSinceEpoch.toString();

        return Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _CreateMenuItem(
                icon: Icons.person_add_alt_1_outlined,
                iconBg: isDark
                    ? const Color(0xFF16264A)
                    : AppShellTokens.skyBg,
                iconColor: isDark
                    ? const Color(0xFF93C5FD)
                    : AppShellTokens.blue,
                title: 'New lead',
                subtitle: 'Add a buyer or tenant enquiry',
                shortcut: 'L',
                isDark: isDark,
                onTap: () {
                  close();
                  _navigateTo(context, '/requirements?action=add&t=$stamp');
                },
              ),
              _CreateMenuItem(
                icon: Icons.add_home_work_outlined,
                iconBg: isDark
                    ? AppShellTokens.emeraldBgDark
                    : AppShellTokens.emeraldBg,
                iconColor: isDark
                    ? AppShellTokens.emeraldLightText
                    : AppShellTokens.emerald,
                title: 'Add property',
                subtitle: 'List a new unit for rent or sale',
                shortcut: 'P',
                isDark: isDark,
                onTap: () {
                  close();
                  _navigateTo(context, '/properties?action=add&t=$stamp');
                },
              ),
              _CreateMenuItem(
                icon: Icons.event_available_outlined,
                iconBg: isDark
                    ? const Color(0xFF2E2A22)
                    : AppShellTokens.amberBg,
                iconColor: isDark
                    ? const Color(0xFFFBBF24)
                    : AppShellTokens.amber,
                title: 'Schedule site visit',
                subtitle: 'Book a property visit with a client',
                shortcut: 'F',
                isDark: isDark,
                onTap: () {
                  close();
                  _navigateTo(context, '/dashboard');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTriggerButton({
    required BuildContext context,
    required bool isOpen,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: 'Quick Create',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              height: AppShellTokens.headerButtonSize,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  AppShellTokens.headerButtonRadius,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: AppShellTokens.createButtonGradient,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppShellTokens.emeraldDark.withValues(
                      alpha: _hovered ? 0.70 : 0.55,
                    ),
                    blurRadius: _hovered ? 16 : 12,
                    spreadRadius: -4,
                    offset: Offset(0, _hovered ? 6 : 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 7),
                  const Text(
                    'Create',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    width: 1,
                    height: 15,
                    color: Colors.white.withValues(alpha: 0.30),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateMenuItem extends StatefulWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String shortcut;
  final bool isDark;
  final VoidCallback onTap;

  const _CreateMenuItem({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.shortcut,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_CreateMenuItem> createState() => _CreateMenuItemState();
}

class _CreateMenuItemState extends State<_CreateMenuItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered
            ? AppShellTokens.hoverBg(widget.isDark)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: widget.iconBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    widget.icon,
                    size: 16,
                    color: widget.iconColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppShellTokens.textPrimary(widget.isDark),
                        ),
                      ),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppShellTokens.textMuted(widget.isDark),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isDark
                        ? AppShellTokens.darkInputFill
                        : AppShellTokens.lightBg,
                    borderRadius: BorderRadius.circular(5),
                    border: Border(
                      top: BorderSide(
                        color: AppShellTokens.border(widget.isDark),
                      ),
                      left: BorderSide(
                        color: AppShellTokens.border(widget.isDark),
                      ),
                      right: BorderSide(
                        color: AppShellTokens.border(widget.isDark),
                      ),
                      bottom: BorderSide(
                        color: AppShellTokens.border(widget.isDark),
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    widget.shortcut,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppShellTokens.textMuted(widget.isDark),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
