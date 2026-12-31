import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';
import '../../models/user_model.dart';
import 'employees_tokens.dart';

/// Displays a floating pill toast matching `.pkf-toast` in `fixes.css` / `employees.html`.
void showEmToast(
  BuildContext context,
  String message, {
  bool isError = false,
  IconData? icon,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      elevation: 8,
      backgroundColor: isError ? const Color(0xFF991B1B) : const Color(0xFF111827),
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      duration: const Duration(milliseconds: 2400),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon ??
                (isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_rounded),
            size: 16,
            color: isError ? const Color(0xFFFCA5A5) : const Color(0xFF34D399),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Staggered entrance animation matching `.pg > * { animation: pgIn .45s ease both }`.
class EmEntranceItem extends StatefulWidget {
  final int index;
  final Widget child;

  const EmEntranceItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<EmEntranceItem> createState() => _EmEntranceItemState();
}

class _EmEntranceItemState extends State<EmEntranceItem> {
  bool _visible = false;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index * 40).clamp(0, 200);
    if (delayMs == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _visible = true);
      });
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOut,
      opacity: _visible ? 1.0 : 0.0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOut,
        offset: _visible ? Offset.zero : const Offset(0, 0.03),
        child: widget.child,
      ),
    );
  }
}

/// Animated 36x20 toggle switch matching `.tgl` in `pages.css` / `employees.html`.
class EmToggleSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const EmToggleSwitch({
    super.key,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = EmTokens.isDark(context);
    final offColor = isDark
        ? AppShellTokens.darkToggleOff
        : const Color(0xFFD1D5DB);
    final trackColor = value ? EmTokens.greenBright : offColor;

    return MouseRegion(
      cursor: onChanged != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: onChanged == null ? 0.5 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            width: 36,
            height: 20,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: BorderRadius.circular(999),
            ),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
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
          ),
        ),
      ),
    );
  }
}

/// Top KPI metric card matching `.em-k` in `employees.html`.
class EmKpiCard extends StatefulWidget {
  final String label;
  final String value;
  final String hint;
  final Color dot;
  final bool selected;
  final VoidCallback? onTap;

  const EmKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.hint,
    required this.dot,
    this.selected = false,
    this.onTap,
  });

  @override
  State<EmKpiCard> createState() => _EmKpiCardState();
}

class _EmKpiCardState extends State<EmKpiCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final borderColor = widget.selected
        ? EmTokens.green
        : (_hovered ? EmTokens.greenBright.withValues(alpha: 0.5) : EmTokens.line(context));

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: EmTokens.panelBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: widget.selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: widget.dot,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: EmTokens.ink(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                widget.value,
                style: AppShellTokens.inter(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: EmTokens.ink(context),
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.hint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 11.5,
                  color: EmTokens.muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Login-off warning banner matching `.em-warn` in `employees.html`.
class EmLoginOffBanner extends StatelessWidget {
  final String names;
  final VoidCallback onShow;

  const EmLoginOffBanner({
    super.key,
    required this.names,
    required this.onShow,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = EmTokens.isDark(context);
    final bg = isDark ? EmTokens.amberBgDark : EmTokens.amberBg;
    final line = isDark ? EmTokens.amberLineDark : EmTokens.amberLine;
    final ink = isDark ? EmTokens.amberInkDark : EmTokens.amberInk;
    final deep = isDark ? EmTokens.amberDeepDark : EmTokens.amberDeep;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: line),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lock_outline_rounded,
            color: isDark ? EmTokens.amberDeepDark : EmTokens.amber,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: AppShellTokens.inter(fontSize: 13, color: ink),
                children: [
                  TextSpan(
                    text: names,
                    style: TextStyle(fontWeight: FontWeight.w700, color: deep),
                  ),
                  const TextSpan(text: " can’t log in right now."),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: onShow,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 30),
              foregroundColor: deep,
              backgroundColor: EmTokens.panelBg(context),
              side: BorderSide(color: line),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 0),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(7),
              ),
            ),
            child: Text(
              'Show them',
              style: AppShellTokens.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: deep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pill filter chip matching `.em-tools .chip` in `employees.html`.
class EmFilterChip extends StatefulWidget {
  final String label;
  final String? count;
  final bool selected;
  final VoidCallback onTap;

  const EmFilterChip({
    super.key,
    required this.label,
    this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  State<EmFilterChip> createState() => _EmFilterChipState();
}

class _EmFilterChipState extends State<EmFilterChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = EmTokens.isDark(context);
    final selectedBg = EmTokens.green;
    final idleBg = _hovered
        ? EmTokens.rowHoverBg(context)
        : EmTokens.panelBg(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: widget.selected ? selectedBg : idleBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: widget.selected
                  ? EmTokens.green
                  : EmTokens.line(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: widget.selected ? Colors.white : EmTokens.ink(context),
                ),
              ),
              if (widget.count != null) ...[
                const SizedBox(width: 7),
                Text(
                  widget.count!,
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: widget.selected
                        ? const Color(0xFFD1FAE5)
                        : (isDark
                            ? AppShellTokens.darkMuted
                            : EmTokens.muted(context)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Role pill badge matching `.bdg` in `pages.css` / `employees.html`.
class EmRoleBadge extends StatelessWidget {
  final String role;
  const EmRoleBadge({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: EmTokens.roleBg(role, dark: dark),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            role,
            style: AppShellTokens.inter(
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
              color: EmTokens.roleColor(role, dark: dark),
            ),
          ),
        ],
      ),
    );
  }
}

/// Per-employee workload metrics for [EmDetailPanel] (`.em-wl` grid).
class EmWorkloadStats {
  final int primary;
  final int secondary;
  final int addedLeads;
  final int propertiesAdded;
  final int tertiary;
  final int quaternary;

  const EmWorkloadStats({
    this.primary = 0,
    this.secondary = 0,
    this.addedLeads = 0,
    this.propertiesAdded = 0,
    this.tertiary = 0,
    this.quaternary = 0,
  });
}

/// Sticky right-side detail panel matching `.em-det` in `employees.html`.
class EmDetailPanel extends StatelessWidget {
  final UserModel user;
  final bool canEdit;
  final bool canDelete;
  final bool canToggle;
  final bool canOpen;
  final EmWorkloadStats workload;
  final bool loadingWorkload;
  final VoidCallback onCall;
  final VoidCallback onEdit;
  final VoidCallback onOpenProfile;
  final ValueChanged<bool> onToggleLogin;
  final VoidCallback? onResetPassword;
  final VoidCallback onRemove;

  const EmDetailPanel({
    super.key,
    required this.user,
    required this.canEdit,
    required this.canDelete,
    required this.canToggle,
    required this.canOpen,
    this.workload = const EmWorkloadStats(),
    this.loadingWorkload = false,
    required this.onCall,
    required this.onEdit,
    required this.onOpenProfile,
    required this.onToggleLogin,
    this.onResetPassword,
    required this.onRemove,
  });

  String get _initials {
    final parts = user.fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    final loginOn = user.isActive;
    final removeColor = dark ? EmTokens.redTextDark : EmTokens.redText;
    final removeBorder = dark
        ? const Color(0xFF7F1D1D)
        : const Color(0xFFFECACA);

    return Container(
      decoration: BoxDecoration(
        color: EmTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EmTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: EmTokens.rowHoverBg(context),
              border: Border(
                bottom: BorderSide(color: EmTokens.line(context)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _avatar(context, 54, 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: EmTokens.ink(context),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              EmRoleBadge(role: user.roleName),
                              Text(
                                loginOn ? 'Can log in' : 'Login off',
                                style: AppShellTokens.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: loginOn
                                      ? (dark
                                          ? AppShellTokens.emeraldLightText
                                          : EmTokens.green)
                                      : EmTokens.muted(context),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed:
                            user.mobile == null || user.mobile!.isEmpty
                                ? null
                                : onCall,
                        style: FilledButton.styleFrom(
                          backgroundColor: EmTokens.green,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 38),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(
                          'Call',
                          style: AppShellTokens.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: canEdit ? onEdit : null,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          foregroundColor: EmTokens.ink(context),
                          side: BorderSide(color: EmTokens.line(context)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(
                          'Edit details',
                          style: AppShellTokens.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: EmTokens.ink(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('CONTACT', style: _sec(context)),
                const SizedBox(height: 6),
                _kv(context, 'Email', user.email),
                _kv(
                  context,
                  'Mobile',
                  user.mobile?.isNotEmpty == true ? user.mobile! : '—',
                ),
                _kv(
                  context,
                  user.lastLoginAt != null && user.lastLoginAt!.isNotEmpty
                      ? 'Last login'
                      : 'Joined',
                  _formatContactDate(
                    user.lastLoginAt != null && user.lastLoginAt!.isNotEmpty
                        ? user.lastLoginAt
                        : user.createdAt,
                  ),
                ),
                const SizedBox(height: 10),
                Text('WORKLOAD', style: _sec(context)),
                const SizedBox(height: 6),
                _buildWorkloadGrid(context),
                if (canOpen) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: onOpenProfile,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      foregroundColor: EmTokens.ink(context),
                      side: BorderSide(color: EmTokens.line(context)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    child: Text(
                      'Open full profile →',
                      style: AppShellTokens.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: EmTokens.ink(context),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: EmTokens.line(context)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Login access',
                              style: AppShellTokens.inter(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: EmTokens.ink(context),
                              ),
                            ),
                            Text(
                              'Can sign in and receive work',
                              style: AppShellTokens.inter(
                                fontSize: 11.5,
                                color: EmTokens.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      EmToggleSwitch(
                        key: ValueKey('em-login-panel-${user.id}'),
                        value: loginOn,
                        onChanged: canToggle ? onToggleLogin : null,
                      ),
                    ],
                  ),
                ),
                if ((canEdit && onResetPassword != null) || canDelete) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (canEdit && onResetPassword != null)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onResetPassword,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              foregroundColor: EmTokens.ink(context),
                              side: BorderSide(color: EmTokens.line(context)),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: Text(
                              'Reset password',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: EmTokens.ink(context),
                              ),
                            ),
                          ),
                        ),
                      if (canEdit && onResetPassword != null && canDelete)
                        const SizedBox(width: 8),
                      if (canDelete)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onRemove,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              foregroundColor: removeColor,
                              side: BorderSide(color: removeBorder),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: Text(
                              'Remove employee',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: removeColor,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar(BuildContext context, double size, double fontSize) {
    final dark = EmTokens.isDark(context);
    final photo = user.profilePhoto;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: EmTokens.roleBg(user.roleName, dark: dark),
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: photo != null && photo.isNotEmpty
          ? CrmNetworkImage(
              url: photo,
              width: size,
              height: size,
              fit: BoxFit.cover,
            )
          : Text(
              _initials,
              style: AppShellTokens.inter(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: EmTokens.roleColor(user.roleName, dark: dark),
              ),
            ),
    );
  }

  TextStyle _sec(BuildContext context) => AppShellTokens.inter(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: EmTokens.muted(context),
      );

  Widget _buildWorkloadGrid(BuildContext context) {
    final items = [
      (label: 'Total leads', value: workload.primary),
      (label: 'Follow-ups due', value: workload.tertiary),
      (label: 'Deals won', value: workload.quaternary),
      (label: 'Property added', value: workload.propertiesAdded),
    ];

    Widget tile(String label, int val) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: EmTokens.headerRowBg(context),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: 11,
                color: EmTokens.muted(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              loadingWorkload && val == 0 ? '—' : '$val',
              style: AppShellTokens.inter(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: EmTokens.ink(context),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tile(items[0].label, items[0].value)),
            const SizedBox(width: 8),
            Expanded(child: tile(items[1].label, items[1].value)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: tile(items[2].label, items[2].value)),
            const SizedBox(width: 8),
            Expanded(child: tile(items[3].label, items[3].value)),
          ],
        ),
      ],
    );
  }

  String _formatContactDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    final dt = DateTime.tryParse(raw.trim())?.toLocal();
    if (dt == null) return raw;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    final hasTime = dt.hour != 0 || dt.minute != 0;
    if (day == today) {
      return hasTime ? 'Today, $hour12:$min $ampm' : 'Today';
    }
    if (day == today.subtract(const Duration(days: 1))) {
      return hasTime ? 'Yesterday, $hour12:$min $ampm' : 'Yesterday';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Widget _kv(BuildContext context, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            k,
            style: AppShellTokens.inter(
              fontSize: 12.5,
              color: EmTokens.ink2(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: EmTokens.ink(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Role summary card matching `.em-role` in `employees.html`.
class EmRoleSummaryCard extends StatelessWidget {
  final String title;
  final Color badgeColor;
  final Color badgeBg;
  final int count;
  final String blurb;
  final List<UserModel> people;
  final ValueChanged<UserModel>? onPersonTap;
  final Widget? emptyChild;
  final bool showPeople;

  const EmRoleSummaryCard({
    super.key,
    required this.title,
    required this.badgeColor,
    required this.badgeBg,
    required this.count,
    required this.blurb,
    required this.people,
    this.onPersonTap,
    this.emptyChild,
    this.showPeople = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EmTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EmTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    title,
                    style: AppShellTokens.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: badgeColor,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '$count',
                style: AppShellTokens.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: EmTokens.ink(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            blurb,
            style: AppShellTokens.inter(
              fontSize: 12.5,
              color: EmTokens.ink2(context),
              height: 1.5,
            ),
          ),
          if (showPeople) ...[
            const SizedBox(height: 12),
            if (people.isEmpty)
              emptyChild ??
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: EmTokens.line(context)),
                    ),
                    child: Text(
                      'No one in this role yet.',
                      textAlign: TextAlign.center,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        color: EmTokens.muted(context),
                      ),
                    ),
                  )
            else
              ...people.map((u) {
                final ini = u.fullName.trim().isEmpty
                    ? '?'
                    : u.fullName
                        .trim()
                        .split(RegExp(r'\s+'))
                        .map((p) => p.isNotEmpty ? p[0] : '')
                        .take(2)
                        .join()
                        .toUpperCase();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Material(
                    color: EmTokens.headerRowBg(context),
                    borderRadius: BorderRadius.circular(9),
                    child: InkWell(
                      onTap: onPersonTap == null ? null : () => onPersonTap!(u),
                      borderRadius: BorderRadius.circular(9),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: badgeBg,
                              child: Text(
                                ini,
                                style: AppShellTokens.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                u.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppShellTokens.inter(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: EmTokens.ink(context),
                                ),
                              ),
                            ),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: u.isActive
                                    ? EmTokens.greenBright
                                    : const Color(0xFFD1D5DB),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}

/// Option descriptor for [EmSegmentedToggle] and [EmSelectDropdown].
class EmSegmentOption {
  final String key;
  final String label;

  const EmSegmentOption({required this.key, required this.label});
}

/// Pill segmented toggle matching `.seg2` in `employee-tree.html`.
class EmSegmentedToggle extends StatelessWidget {
  final List<EmSegmentOption> options;
  final String selectedKey;
  final ValueChanged<String> onSelected;

  const EmSegmentedToggle({
    super.key,
    required this.options,
    required this.selectedKey,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EmTokens.panelBg(context),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: EmTokens.line(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((opt) {
          final active = opt.key == selectedKey;
          return Padding(
            padding: const EdgeInsets.only(right: 2),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onSelected(opt.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? (dark
                            ? const Color(0xFF273142)
                            : const Color(0xFF111827))
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    opt.label,
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? Colors.white : EmTokens.muted(context),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Option item for [EmSelectDropdown].
class EmSelectOption<T> {
  final T value;
  final String label;

  const EmSelectOption({required this.value, required this.label});
}

/// Custom animated dropdown matching `.pkd` in `assets/dropdown.css`
/// and `employees.html`.
class EmSelectDropdown<T> extends StatelessWidget {
  final T? value;
  final List<EmSelectOption<T>> options;
  final ValueChanged<T?> onChanged;
  final String? Function(T?)? validator;
  final String hintText;
  final IconData? leadingIcon;
  final double? menuMaxHeight;

  const EmSelectDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.validator,
    this.hintText = 'Select...',
    this.leadingIcon,
    this.menuMaxHeight = 240,
  });

  @override
  Widget build(BuildContext context) {
    return FormField<T>(
      initialValue: value,
      validator: validator,
      builder: (fieldState) {
        final effectiveValue = fieldState.value;
        return _EmSelectDropdownBody<T>(
          value: effectiveValue,
          options: options,
          hintText: hintText,
          leadingIcon: leadingIcon,
          menuMaxHeight: menuMaxHeight ?? 240,
          errorText: fieldState.errorText,
          onChanged: (next) {
            fieldState.didChange(next);
            onChanged(next);
          },
        );
      },
    );
  }
}

class _EmSelectDropdownBody<T> extends StatefulWidget {
  final T? value;
  final List<EmSelectOption<T>> options;
  final ValueChanged<T?> onChanged;
  final String hintText;
  final IconData? leadingIcon;
  final double menuMaxHeight;
  final String? errorText;

  const _EmSelectDropdownBody({
    required this.value,
    required this.options,
    required this.onChanged,
    required this.hintText,
    required this.leadingIcon,
    required this.menuMaxHeight,
    required this.errorText,
  });

  @override
  State<_EmSelectDropdownBody<T>> createState() =>
      _EmSelectDropdownBodyState<T>();
}

class _EmSelectDropdownBodyState<T> extends State<_EmSelectDropdownBody<T>> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _entry;
  bool _hovered = false;
  T? _hoveredOption;

  bool get _isOpen => _entry != null;

  @override
  void didUpdateWidget(covariant _EmSelectDropdownBody<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_entry != null &&
        (oldWidget.value != widget.value ||
            oldWidget.options != widget.options)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _entry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _removeOverlay(notify: false);
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _removeOverlay();
    } else {
      _openOverlay();
    }
  }

  void _removeOverlay({bool notify = true}) {
    _entry?.remove();
    _entry = null;
    _hoveredOption = null;
    if (notify && mounted) setState(() {});
  }

  void _openOverlay() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final triggerSize = renderBox.size;
    final triggerOffset = renderBox.localToGlobal(Offset.zero);
    final media = MediaQuery.of(context);
    final screenH = media.size.height;
    final spaceBelow =
        screenH - (triggerOffset.dy + triggerSize.height) - 12;
    final estimatedH = (widget.options.length * 40.0 + 16.0)
        .clamp(48.0, widget.menuMaxHeight);
    final openUpward = spaceBelow < estimatedH && triggerOffset.dy > estimatedH;

    _entry = OverlayEntry(
      builder: (overlayContext) {
        final dark = EmTokens.isDark(context);
        final popBg = AppShellTokens.surface(dark);
        final popBorder = dark ? EmTokens.line(context) : const Color(0xFFE5E7EB);
        final activeBg =
            dark ? const Color(0x2210B981) : AppShellTokens.emeraldBg;
        final activeFg =
            dark ? AppShellTokens.emeraldLightText : const Color(0xFF047857);

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeOverlay,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor:
                  openUpward ? Alignment.topLeft : Alignment.bottomLeft,
              followerAnchor:
                  openUpward ? Alignment.bottomLeft : Alignment.topLeft,
              offset: Offset(0, openUpward ? -6 : 6),
              child: Material(
                type: MaterialType.transparency,
                child: SizedBox(
                  width: triggerSize.width,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) {
                      final scale = 0.97 + (0.03 * t);
                      final dy = (openUpward ? 4.0 : -4.0) * (1.0 - t);
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, dy),
                          child: Transform.scale(
                            scale: scale,
                            alignment: openUpward
                                ? Alignment.bottomCenter
                                : Alignment.topCenter,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      constraints: BoxConstraints(maxHeight: widget.menuMaxHeight),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: popBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: popBorder),
                        boxShadow: AppShellTokens.popoverShadow(dark),
                      ),
                      child: Scrollbar(
                        thumbVisibility: false,
                        radius: const Radius.circular(6),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: widget.options.map((opt) {
                              final selected = opt.value == widget.value;
                              final isHover = _hoveredOption == opt.value;
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                onEnter: (_) {
                                  if (_hoveredOption != opt.value) {
                                    _hoveredOption = opt.value;
                                    _entry?.markNeedsBuild();
                                  }
                                },
                                onExit: (_) {
                                  if (_hoveredOption == opt.value) {
                                    _hoveredOption = null;
                                    _entry?.markNeedsBuild();
                                  }
                                },
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    widget.onChanged(opt.value);
                                    _removeOverlay();
                                  },
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 36),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? activeBg
                                          : isHover
                                              ? EmTokens.rowHoverBg(context)
                                              : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            opt.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppShellTokens.inter(
                                              fontSize: 13,
                                              fontWeight: selected
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                              color: selected
                                                  ? activeFg
                                                  : EmTokens.ink(context),
                                            ),
                                          ),
                                        ),
                                        if (selected) ...[
                                          const SizedBox(width: 8),
                                          Icon(
                                            Icons.check_rounded,
                                            size: 15,
                                            color: activeFg,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context, rootOverlay: true).insert(_entry!);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    final selectedOpt = widget.options
        .where((o) => o.value == widget.value)
        .firstOrNull;
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;

    final borderColor = hasError
        ? EmTokens.red
        : _isOpen
            ? EmTokens.greenBright
            : _hovered
                ? (dark
                    ? const Color(0xFF475569)
                    : const Color(0xFFD1D5DB))
                : EmTokens.line(context);

    final chevColor = _isOpen
        ? (dark ? AppShellTokens.emeraldLightText : const Color(0xFF047857))
        : EmTokens.muted(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        CompositedTransformTarget(
          link: _layerLink,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleMenu,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppShellTokens.surface(dark),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: borderColor,
                    width: _isOpen ? 1.3 : 1,
                  ),
                  boxShadow: _isOpen
                      ? [
                          BoxShadow(
                            color: EmTokens.greenBright.withValues(alpha: 0.14),
                            spreadRadius: 3,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    if (widget.leadingIcon != null) ...[
                      Icon(
                        widget.leadingIcon,
                        size: 16,
                        color: EmTokens.muted(context),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        selectedOpt?.label ?? widget.hintText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: selectedOpt != null
                              ? FontWeight.w500
                              : FontWeight.w400,
                          color: selectedOpt != null
                              ? EmTokens.ink(context)
                              : EmTokens.muted(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: _isOpen ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: chevColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              widget.errorText!,
              style: AppShellTokens.inter(
                fontSize: 11.5,
                color: EmTokens.redText,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
