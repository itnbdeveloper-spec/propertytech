import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/theme/theme_manager.dart';

/// Bottom sidebar user card (`.side-user`) matching `index.html`:
/// bordered `10px` radius card, `28x28` emerald initials/photo avatar,
/// bold name, `Role • PropKart` (or email) subtitle, and animated `›` chevron.
class UserProfileCard extends StatefulWidget {
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final VoidCallback? onTap;
  final bool isCollapsed;
  final bool isActive;

  const UserProfileCard({
    super.key,
    required this.name,
    required this.email,
    this.role = '',
    this.avatarUrl,
    this.onTap,
    this.isCollapsed = false,
    this.isActive = false,
  });

  @override
  State<UserProfileCard> createState() => _UserProfileCardState();
}

class _UserProfileCardState extends State<UserProfileCard> {
  bool _hovered = false;

  String get _initials {
    final trimmed = widget.name.trim();
    if (trimmed.isEmpty) return 'PA';
    return trimmed
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .take(2)
        .map((e) => e[0])
        .join()
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark ||
        ThemeManager().isDarkMode;
    final displayName = widget.name.trim().isNotEmpty ? widget.name.trim() : 'User';
    final subtitle = widget.role.trim().isNotEmpty
        ? '${widget.role.trim()} • PropKart'
        : widget.email.trim();

    final avatarBg = isDark
        ? AppShellTokens.emeraldBgDark
        : AppShellTokens.emeraldAvatarBg;
    final avatarFg = isDark
        ? AppShellTokens.emeraldLightText
        : AppShellTokens.emerald;

    final avatar = Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: avatarBg,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: widget.avatarUrl != null && widget.avatarUrl!.isNotEmpty
          ? Image.network(
              widget.avatarUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Text(
                _initials,
                style: AppShellTokens.inter(
                  color: avatarFg,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : Text(
              _initials,
              style: AppShellTokens.inter(
                color: avatarFg,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
    );

    final Color bg;
    final Color borderColor;
    if (widget.isActive) {
      bg = isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
      borderColor = isDark
          ? AppShellTokens.emeraldLightText
          : AppShellTokens.emerald2;
    } else if (_hovered) {
      bg = isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.tealBg;
      borderColor = isDark
          ? AppShellTokens.emerald2.withValues(alpha: 0.45)
          : AppShellTokens.emeraldLine;
    } else {
      bg = isDark
          ? AppShellTokens.darkPopoverSurface.withValues(alpha: 0.55)
          : AppShellTokens.lightSurface;
      borderColor = AppShellTokens.topbarBorder(isDark);
    }

    if (widget.isCollapsed) {
      return Tooltip(
        message: subtitle.isNotEmpty ? '$displayName ($subtitle)' : displayName,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: widget.onTap ?? () => GoRouter.maybeOf(context)?.go('/profile'),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor, width: 1),
                ),
                child: Center(child: avatar),
              ),
            ),
          ),
        ),
      );
    }

    return Tooltip(
      message: 'Open my profile',
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: widget.onTap ?? () => GoRouter.maybeOf(context)?.go('/profile'),
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: Row(
                children: [
                  avatar,
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppShellTokens.inter(
                            color: AppShellTokens.textPrimary(isDark),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              color: AppShellTokens.textMuted(isDark),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              height: 1.25,
                            ),
                          ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    transform: Matrix4.translationValues(
                      _hovered ? 2.0 : 0.0,
                      0,
                      0,
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: (_hovered || widget.isActive)
                          ? (isDark
                              ? AppShellTokens.emeraldLightText
                              : AppShellTokens.emerald)
                          : (isDark
                              ? AppShellTokens.darkMuted
                              : AppShellTokens.lightMuted2),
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
