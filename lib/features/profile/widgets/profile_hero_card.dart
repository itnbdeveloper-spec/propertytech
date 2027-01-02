import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/design_system/widgets/crm_network_image.dart';
import '../../auth/models/user_model.dart';

/// Top hero banner card (`.pf-hero`) matching `profile.html`, displaying the
/// green radial cover art, overlapping circular avatar with hover overlay and
/// camera upload/remove popover, identity tags, and mini stat tiles.
class ProfileHeroCard extends StatefulWidget {
  final UserModel user;
  final String formattedCreatedDate;
  final String organisationName;
  final int autoLogoutHours;
  final bool isUploadingPhoto;
  final String? photoMessage;
  final bool photoMessageIsError;
  final VoidCallback onUploadPhoto;
  final VoidCallback onRemovePhoto;

  const ProfileHeroCard({
    super.key,
    required this.user,
    required this.formattedCreatedDate,
    required this.organisationName,
    required this.autoLogoutHours,
    required this.isUploadingPhoto,
    this.photoMessage,
    this.photoMessageIsError = false,
    required this.onUploadPhoto,
    required this.onRemovePhoto,
  });

  @override
  State<ProfileHeroCard> createState() => _ProfileHeroCardState();
}

class _ProfileHeroCardState extends State<ProfileHeroCard> {
  bool _avatarHovered = false;
  bool _camHovered = false;
  bool _photoMenuOpen = false;
  final LayerLink _menuLink = LayerLink();
  OverlayEntry? _menuOverlay;

  @override
  void dispose() {
    _removeMenuOverlay();
    super.dispose();
  }

  void _removeMenuOverlay() {
    _menuOverlay?.remove();
    _menuOverlay = null;
    _photoMenuOpen = false;
  }

  void _handleAvatarTap() {
    if (widget.isUploadingPhoto) return;
    final hasPhoto = (widget.user.profilePhoto ?? '').trim().isNotEmpty;
    if (!hasPhoto) {
      widget.onUploadPhoto();
      return;
    }
    if (_photoMenuOpen) {
      _removeMenuOverlay();
      return;
    }
    _showPhotoMenu();
  }

  void _showPhotoMenu() {
    _removeMenuOverlay();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _photoMenuOpen = true;
    _menuOverlay = OverlayEntry(
      builder: (overlayCtx) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeMenuOverlay,
              ),
            ),
            CompositedTransformFollower(
              link: _menuLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomLeft,
              followerAnchor: Alignment.topLeft,
              offset: const Offset(0, 8),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: 196,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppShellTokens.darkPopoverSurface
                        : AppShellTokens.lightSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppShellTokens.border(isDark)),
                    boxShadow: AppShellTokens.popoverShadow(isDark),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                        child: Text(
                          'Profile photo',
                          style: AppShellTokens.inter(
                            fontSize: 11,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ),
                      _PhotoMenuRow(
                        icon: Icons.upload_rounded,
                        label: 'Upload new photo',
                        color: AppShellTokens.textPrimary(isDark),
                        isDark: isDark,
                        onTap: () {
                          _removeMenuOverlay();
                          widget.onUploadPhoto();
                        },
                      ),
                      _PhotoMenuRow(
                        icon: Icons.delete_outline_rounded,
                        label: 'Remove photo',
                        color: isDark
                            ? AppShellTokens.dangerLightText
                            : AppShellTokens.danger,
                        isDark: isDark,
                        onTap: () {
                          _removeMenuOverlay();
                          widget.onRemovePhoto();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    Overlay.of(context).insert(_menuOverlay!);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = widget.user;
    final hasPhoto = (user.profilePhoto ?? '').trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 1100;
          final isPhone = constraints.maxWidth < 680;
          final avatarWidget = _buildAvatar(isDark: isDark, hasPhoto: hasPhoto);
          final identityWidget = _buildIdentity(isDark: isDark, user: user);
          final miniStatsWidget = _buildMiniStats(
            isDark: isDark,
            user: user,
            isPhone: isPhone,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cover banner (.pf-cover)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(13),
                ),
                child: SizedBox(
                  height: 90,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xFF15803D),
                              Color(0xFF16A34A),
                              Color(0xFF22C55E),
                            ],
                            stops: [0.0, 0.6, 1.0],
                          ),
                        ),
                      ),
                      CustomPaint(painter: _CoverBubblesPainter()),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isPhone ? 14 : 20,
                  0,
                  isPhone ? 14 : 20,
                  18,
                ),
                child: isCompact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Transform.translate(
                            offset: const Offset(0, -48),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                avatarWidget,
                                if (!isPhone) ...[
                                  const SizedBox(width: 18),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 56),
                                      child: identityWidget,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (isPhone)
                            Transform.translate(
                              offset: const Offset(0, -34),
                              child: identityWidget,
                            ),
                          if (isPhone) const SizedBox(height: 0),
                          Transform.translate(
                            offset: Offset(0, isPhone ? -18 : -28),
                            child: miniStatsWidget,
                          ),
                        ],
                      )
                    : SizedBox(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Transform.translate(
                              offset: const Offset(0, -48),
                              child: avatarWidget,
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: identityWidget,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: miniStatsWidget,
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAvatar({required bool isDark, required bool hasPhoto}) {
    final borderColor =
        isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface;

    return CompositedTransformTarget(
      link: _menuLink,
      child: SizedBox(
        width: 116,
        height: 116,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _avatarHovered = true),
              onExit: (_) => setState(() => _avatarHovered = false),
              child: Semantics(
                button: true,
                label: 'Change profile photo',
                child: GestureDetector(
                  onTap: _handleAvatarTap,
                  child: Container(
                    width: 116,
                    height: 116,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor, width: 4),
                      gradient: const RadialGradient(
                        center: Alignment(-0.4, -0.5),
                        radius: 1.0,
                        colors: [Color(0xFF1F2937), Color(0xFF0B1220)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.18),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (widget.isUploadingPhoto)
                            const Center(
                              child: SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              ),
                            )
                          else if (hasPhoto)
                            CrmNetworkImage(
                              url: widget.user.profilePhoto!,
                              fit: BoxFit.cover,
                              width: 116,
                              height: 116,
                              cacheLogicalWidth: 116,
                              error: (_) => _buildCrestFallback(),
                            )
                          else
                            Image.asset(
                              'assets/logo.png',
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _buildCrestFallback(),
                            ),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: _avatarHovered ? 1.0 : 0.0,
                            child: Container(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.55),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.photo_camera_outlined,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Change photo',
                                    style: AppShellTokens.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 2,
              bottom: 4,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _camHovered = true),
                onExit: (_) => setState(() => _camHovered = false),
                child: Semantics(
                  button: true,
                  label: 'Change profile photo',
                  child: GestureDetector(
                    onTap: _handleAvatarTap,
                    child: AnimatedScale(
                      scale: _camHovered ? 1.07 : 1.0,
                      duration: const Duration(milliseconds: 140),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _camHovered
                              ? (isDark
                                    ? AppShellTokens.emeraldBgDark
                                    : const Color(0xFFF0FDF4))
                              : (isDark
                                    ? AppShellTokens.darkPopoverSurface
                                    : AppShellTokens.lightSurface),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppShellTokens.border(isDark),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.18),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.photo_camera_outlined,
                          size: 17,
                          color: isDark
                              ? AppShellTokens.emeraldLightText
                              : const Color(0xFF16A34A),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCrestFallback() {
    final words = widget.user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final initials = words.length >= 2
        ? '${words.first[0]}${words[1][0]}'.toUpperCase()
        : (words.isNotEmpty
              ? words.first
                    .substring(0, words.first.length >= 2 ? 2 : 1)
                    .toUpperCase()
              : 'PK');
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            initials,
            style: AppShellTokens.inter(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              height: 1.0,
              color: const Color(0xFFE8C46A),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'PROPKART',
            style: AppShellTokens.inter(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.0,
              color: const Color(0xFFD6B65C),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentity({required bool isDark, required UserModel user}) {
    final statusActive = user.isActive;
    final msg = (widget.photoMessage ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          user.fullName,
          style: AppShellTokens.inter(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppShellTokens.textPrimary(isDark),
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.mail_outline_rounded,
              size: 14,
              color: AppShellTokens.textSecondary(isDark),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                user.email,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
            ),
          ],
        ),
        if (msg.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              msg,
              style: AppShellTokens.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: widget.photoMessageIsError
                    ? (isDark
                          ? AppShellTokens.dangerLightText
                          : AppShellTokens.danger)
                    : (isDark
                          ? AppShellTokens.emeraldLightText
                          : const Color(0xFF16A34A)),
              ),
            ),
          )
        else
          const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _BadgeChip(
              backgroundColor: isDark
                  ? const Color(0xFF221F45)
                  : AppShellTokens.violetBg,
              foregroundColor: isDark
                  ? const Color(0xFFC4B5FD)
                  : const Color(0xFF6D28D9),
              icon: Icons.shield_outlined,
              label: user.role,
            ),
            _BadgeChip(
              backgroundColor: statusActive
                  ? (isDark
                        ? AppShellTokens.emeraldBgDark
                        : AppShellTokens.emeraldBg)
                  : (isDark
                        ? AppShellTokens.dangerBgDark
                        : AppShellTokens.dangerBg),
              foregroundColor: statusActive
                  ? (isDark
                        ? AppShellTokens.emeraldLightText
                        : AppShellTokens.emerald)
                  : (isDark
                        ? AppShellTokens.dangerLightText
                        : AppShellTokens.danger),
              leadingDot: true,
              label: statusActive ? 'Active account' : 'Inactive account',
            ),
            _BadgeChip(
              backgroundColor: isDark
                  ? AppShellTokens.surface(true)
                  : AppShellTokens.lightSurface,
              foregroundColor: AppShellTokens.textSecondary(isDark),
              borderColor: AppShellTokens.border(isDark),
              icon: Icons.calendar_today_outlined,
              label: 'Joined ${widget.formattedCreatedDate}',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMiniStats({
    required bool isDark,
    required UserModel user,
    required bool isPhone,
  }) {
    final twoFactorOn = user.mfaEnabled;
    final items = [
      _MiniStatBox(
        icon: Icons.business_outlined,
        iconBg: isDark ? AppShellTokens.emeraldBgDark : const Color(0xFFF0FDF4),
        iconColor:
            isDark ? AppShellTokens.emeraldLightText : const Color(0xFF16A34A),
        label: 'Organisation',
        value: widget.organisationName,
        valueColor: AppShellTokens.textPrimary(isDark),
        isDark: isDark,
      ),
      _MiniStatBox(
        icon: Icons.shield_outlined,
        iconBg: twoFactorOn
            ? (isDark ? AppShellTokens.emeraldBgDark : const Color(0xFFF0FDF4))
            : (isDark ? AppShellTokens.dangerBgDark : AppShellTokens.dangerBg),
        iconColor: twoFactorOn
            ? (isDark ? AppShellTokens.emeraldLightText : const Color(0xFF16A34A))
            : (isDark ? AppShellTokens.dangerLightText : AppShellTokens.danger),
        label: 'Two-factor',
        value: twoFactorOn ? 'On' : 'Off',
        valueColor: twoFactorOn
            ? (isDark ? AppShellTokens.emeraldLightText : const Color(0xFF16A34A))
            : (isDark ? AppShellTokens.dangerLightText : AppShellTokens.danger),
        isDark: isDark,
      ),
      _MiniStatBox(
        icon: Icons.schedule_rounded,
        iconBg: isDark ? const Color(0xFF221F45) : AppShellTokens.violetBg,
        iconColor:
            isDark ? const Color(0xFFC4B5FD) : AppShellTokens.violetDark,
        label: 'Auto-logout',
        value: '${widget.autoLogoutHours} hours',
        valueColor: AppShellTokens.textPrimary(isDark),
        isDark: isDark,
      ),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items
          .map(
            (card) => SizedBox(
              width: isPhone ? 156 : 152,
              child: card,
            ),
          )
          .toList(),
    );
  }
}

class _CoverBubblesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Paint()..color = Colors.white.withValues(alpha: 0.12);
    final p2 = Paint()..color = Colors.white.withValues(alpha: 0.10);
    canvas.drawCircle(
      Offset(size.width * 0.20, size.height * 0.60),
      40,
      p1,
    );
    canvas.drawCircle(
      Offset(size.width * 0.55, size.height * 0.30),
      55,
      p2,
    );
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.70),
      48,
      p1,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BadgeChip extends StatelessWidget {
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final IconData? icon;
  final bool leadingDot;
  final String label;

  const _BadgeChip({
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.icon,
    this.leadingDot = false,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: foregroundColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: 12.5, color: foregroundColor),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatBox extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;
  final bool isDark;

  const _MiniStatBox({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 13.5, color: iconColor),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 11,
              color: AppShellTokens.textMuted(isDark),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoMenuRow extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isDark;
  final VoidCallback onTap;

  const _PhotoMenuRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_PhotoMenuRow> createState() => _PhotoMenuRowState();
}

class _PhotoMenuRowState extends State<_PhotoMenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _hovered
                ? AppShellTokens.hoverBg(widget.isDark)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 15, color: widget.color),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.label,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: widget.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
