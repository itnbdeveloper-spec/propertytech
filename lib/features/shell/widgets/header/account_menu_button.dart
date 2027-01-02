import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../../core/security/role_guard.dart';
import '../../../../core/theme/theme_manager.dart';
import '../../../auth/bloc/auth_bloc.dart';
import 'header_popover_anchor.dart';
import 'keyboard_shortcuts_dialog.dart';
import 'theme_picker_dialog.dart';

/// Top-right user pill (`.top-user` / `#ddUser`) and its 300px `.pm`
/// account popover menu.
class AccountMenuButton extends StatefulWidget {
  final HeaderMenuCoordinator? coordinator;
  final String userName;
  final String userRole;
  final String userEmail;
  final bool compact;
  final bool hideDetailsOnNarrow;
  final VoidCallback? onLogout;
  final bool Function(String action)? canAction;

  const AccountMenuButton({
    super.key,
    this.coordinator,
    required this.userName,
    required this.userRole,
    this.userEmail = '',
    this.compact = false,
    this.hideDetailsOnNarrow = false,
    this.onLogout,
    this.canAction,
  });

  @override
  State<AccountMenuButton> createState() => _AccountMenuButtonState();
}

class _AccountMenuButtonState extends State<AccountMenuButton> {
  bool _hovered = false;

  String get _initials {
    final trimmed = widget.userName.trim();
    if (trimmed.isEmpty) return 'PA';
    final parts = trimmed
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .take(2)
        .map((e) => e[0].toUpperCase())
        .join();
    return parts.isEmpty ? 'PA' : parts;
  }

  String get _displayName =>
      widget.userName.trim().isNotEmpty ? widget.userName.trim() : 'Propkart Admin';

  String get _displayRole =>
      widget.userRole.trim().isNotEmpty ? widget.userRole.trim() : 'Admin';

  @override
  Widget build(BuildContext context) {
    return HeaderPopoverAnchor(
      menuId: 'user',
      coordinator: widget.coordinator,
      targetAnchor: Alignment.bottomRight,
      followerAnchor: Alignment.topRight,
      offset: const Offset(0, 10),
      width: AppShellTokens.profileMenuWidth,
      triggerBuilder: (context, isOpen, toggle) => _buildTrigger(
        context,
        isOpen: isOpen,
        onTap: toggle,
      ),
      popoverBuilder: (popoverContext, close) => _buildPopover(
        context,
        popoverContext,
        close,
      ),
    );
  }

  Widget _buildTrigger(
    BuildContext context, {
    required bool isOpen,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = _hovered || isOpen;

    return Semantics(
      button: true,
      label: 'Account menu',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              padding: EdgeInsets.fromLTRB(
                widget.compact ? 2 : 4,
                4,
                widget.compact ? 2 : 8,
                4,
              ),
              decoration: BoxDecoration(
                color: active
                    ? AppShellTokens.hoverBg(isDark)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: active
                      ? AppShellTokens.border(isDark)
                      : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _UserAvatar(
                    initials: _initials,
                    size: widget.compact ? 30 : 32,
                    fontSize: widget.compact ? 10.5 : 11,
                    isDark: isDark,
                  ),
                  if (!widget.compact && !widget.hideDetailsOnNarrow) ...[
                    const SizedBox(width: 8),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: Text(
                            _displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                        ),
                        Text(
                          _displayRole,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.2,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: isOpen ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPopover(
    BuildContext hostContext,
    BuildContext popoverContext,
    VoidCallback close,
  ) {
    final themeManager = ThemeManager();
    return ListenableBuilder(
      listenable: themeManager,
      builder: (context, _) {
        final isDark = Theme.of(hostContext).brightness == Brightness.dark ||
            themeManager.isDarkMode;
        final canActionFn = widget.canAction ?? RoleGuard.canAction;
        final canSwitchThemeMode = canActionFn(
          isDark
              ? 'page.settings.appearance.light'
              : 'page.settings.appearance.dark',
        );
        final isAdmin = RoleGuard.isAdmin(_displayRole);

        return Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Profile header card (.pm-hd)
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: () {
                    close();
                    GoRouter.maybeOf(hostContext)?.go('/profile');
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                AppShellTokens.emeraldBgDark,
                                AppShellTokens.emeraldBgDark2,
                              ]
                            : [
                                AppShellTokens.emeraldBg,
                                AppShellTokens.tealBg,
                              ],
                      ),
                    ),
                    child: Row(
                      children: [
                        _UserAvatar(
                          initials: _initials,
                          size: 42,
                          fontSize: 14,
                          isDark: isDark,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      _displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppShellTokens.textPrimary(isDark),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppShellTokens.darkPopoverSurface
                                          : AppShellTokens.lightSurface,
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(
                                        color: isDark
                                            ? AppShellTokens.emerald2
                                                .withValues(alpha: 0.45)
                                            : AppShellTokens.emeraldLine,
                                      ),
                                    ),
                                    child: Text(
                                      _displayRole,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? AppShellTokens.emeraldLightText
                                            : AppShellTokens.emerald,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (widget.userEmail.trim().isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  widget.userEmail.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppShellTokens.textMuted(isDark),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // APPEARANCE section (.pm-lbl)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                child: Text(
                  'APPEARANCE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ),

              // Theme row
              _PmRow(
                icon: Icons.palette_outlined,
                label: 'Theme',
                subtitle: themeManager.currentTheme.name,
                isDark: isDark,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppShellTokens.emeraldBgDark
                        : AppShellTokens.emeraldBg,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: themeManager.primaryColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (themeManager.isSystemDefault(
                        themeManager.selectedThemeId,
                      )) ...[
                        const SizedBox(width: 5),
                        Text(
                          'Default',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppShellTokens.emeraldLightText
                                : AppShellTokens.emerald,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                onTap: () {
                  close();
                  if (isAdmin) {
                    SetDefaultThemeDialog.show(hostContext);
                  } else {
                    GoRouter.maybeOf(hostContext)?.go('/settings');
                  }
                },
              ),

              // Dark mode row with inline switch (.tgl)
              _PmRow(
                icon: isDark
                    ? Icons.dark_mode_rounded
                    : Icons.dark_mode_outlined,
                label: 'Dark mode',
                isDark: isDark,
                enabled: canSwitchThemeMode,
                trailing: _PmToggleSwitch(isOn: isDark),
                onTap: canSwitchThemeMode
                    ? () {
                        ThemeManager().toggleTheme();
                      }
                    : null,
              ),

              _PmDivider(isDark: isDark),

              _PmRow(
                icon: Icons.person_outline_rounded,
                label: 'My profile',
                isDark: isDark,
                onTap: () {
                  close();
                  GoRouter.maybeOf(hostContext)?.go('/profile');
                },
              ),
              _PmRow(
                icon: Icons.settings_outlined,
                label: 'Settings',
                isDark: isDark,
                onTap: () {
                  close();
                  GoRouter.maybeOf(hostContext)?.go('/settings');
                },
              ),
              _PmRow(
                icon: Icons.keyboard_alt_outlined,
                label: 'Keyboard shortcuts',
                isDark: isDark,
                trailing: _KeyHint(label: '?', isDark: isDark),
                onTap: () {
                  close();
                  KeyboardShortcutsDialog.show(hostContext);
                },
              ),
              _PmRow(
                icon: Icons.help_outline_rounded,
                label: 'Help & support',
                isDark: isDark,
                onTap: () {
                  close();
                  GoRouter.maybeOf(hostContext)?.go('/support');
                },
              ),

              _PmDivider(isDark: isDark),

              _PmRow(
                icon: Icons.logout_rounded,
                label: 'Log out',
                isDark: isDark,
                isDanger: true,
                onTap: () {
                  close();
                  if (widget.onLogout != null) {
                    widget.onLogout!();
                  } else {
                    try {
                      hostContext.read<AuthBloc>().add(LogoutRequested());
                    } catch (_) {}
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final String initials;
  final double size;
  final double fontSize;
  final bool isDark;

  const _UserAvatar({
    required this.initials,
    required this.size,
    required this.fontSize,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark
            ? AppShellTokens.emeraldBgDark
            : AppShellTokens.emeraldAvatarBg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: isDark
              ? AppShellTokens.emeraldLightText
              : AppShellTokens.emerald,
        ),
      ),
    );
  }
}

class _PmDivider extends StatelessWidget {
  final bool isDark;
  const _PmDivider({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      color: AppShellTokens.border(isDark),
    );
  }
}

class _PmRow extends StatefulWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final bool isDark;
  final bool isDanger;
  final bool enabled;
  final VoidCallback? onTap;

  const _PmRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.trailing,
    required this.isDark,
    this.isDanger = false,
    this.enabled = true,
    this.onTap,
  });

  @override
  State<_PmRow> createState() => _PmRowState();
}

class _PmRowState extends State<_PmRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dangerColor = widget.isDark
        ? AppShellTokens.dangerLightText
        : AppShellTokens.danger;
    final iconBg = widget.isDanger
        ? (widget.isDark
            ? AppShellTokens.dangerBgDark
            : AppShellTokens.dangerBg)
        : AppShellTokens.softBg(widget.isDark);
    final iconColor = widget.isDanger
        ? dangerColor
        : AppShellTokens.textSecondary(widget.isDark);
    final labelColor = widget.isDanger
        ? dangerColor
        : AppShellTokens.textPrimary(widget.isDark);

    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.45,
      child: MouseRegion(
        cursor: widget.enabled && widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: _hovered && widget.enabled
              ? AppShellTokens.hoverBg(widget.isDark)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            onTap: widget.enabled ? widget.onTap : null,
            borderRadius: BorderRadius.circular(9),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Icon(widget.icon, size: 15, color: iconColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: labelColor,
                          ),
                        ),
                        if (widget.subtitle != null)
                          Text(
                            widget.subtitle!,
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
                  if (widget.trailing != null) ...[
                    const SizedBox(width: 8),
                    widget.trailing!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PmToggleSwitch extends StatelessWidget {
  final bool isOn;
  const _PmToggleSwitch({required this.isOn});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      width: 36,
      height: 20,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: isOn
            ? AppShellTokens.emerald2
            : (isDark
                ? AppShellTokens.darkToggleOff
                : AppShellTokens.lightHoverBorder),
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        alignment: isOn ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 2,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeyHint extends StatelessWidget {
  final String label;
  final bool isDark;
  const _KeyHint({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg,
        borderRadius: BorderRadius.circular(5),
        border: Border(
          top: BorderSide(color: AppShellTokens.border(isDark)),
          left: BorderSide(color: AppShellTokens.border(isDark)),
          right: BorderSide(color: AppShellTokens.border(isDark)),
          bottom: BorderSide(color: AppShellTokens.border(isDark), width: 2),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppShellTokens.textSecondary(isDark),
        ),
      ),
    );
  }
}
