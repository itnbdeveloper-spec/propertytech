import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/theme_manager.dart';
import '../../../core/theme/theme_presets.dart';
import '../../../core/security/role_guard.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../telecaller/widgets/telecaller_availability_toggle.dart';
import 'package:propkart/core/design_system/tokens/app_breakpoints.dart';
import 'package:propkart/features/search/widgets/ai_search_field.dart';
import 'package:propkart/features/team_messages/models/team_message_model.dart';
import 'package:propkart/features/team_messages/services/team_messages_service.dart';
import 'shell_ui/shell_tokens.dart';

class ModernTopBar extends StatefulWidget {
  final VoidCallback onToggleSidebar;
  final VoidCallback? onQuickAdd;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onMessagesTap;
  final VoidCallback? onLogout;
  final int unreadNotifications;
  final int unreadMessages;
  final String userName;
  final String userRole;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final LayerLink? searchLayerLink;
  final ValueChanged<String>? onSearchChanged;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onSearchOpened;
  final VoidCallback? onSearchCleared;

  const ModernTopBar({
    super.key,
    required this.onToggleSidebar,
    this.onQuickAdd,
    this.onNotificationsTap,
    this.onMessagesTap,
    this.onLogout,
    this.unreadNotifications = 0,
    this.unreadMessages = 0,
    this.userName = 'Super Administrator',
    this.userRole = 'Super Admin',
    this.searchController,
    this.searchFocusNode,
    this.searchLayerLink,
    this.onSearchChanged,
    this.onSearchSubmitted,
    this.onSearchOpened,
    this.onSearchCleared,
  });

  @override
  State<ModernTopBar> createState() => _ModernTopBarState();
}

class _ModernTopBarState extends State<ModernTopBar> {
  bool _isSearchExpanded = false;

  void _showSetDefaultThemeDialog(BuildContext context) {
    final themeManager = ThemeManager();
    final isDark = themeManager.isDarkMode;
    final primaryColor = themeManager.primaryColor;
    String selectedThemeId = themeManager.systemDefaultThemeId;

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
                ),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
              contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.palette_outlined,
                      color: primaryColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Set System Default Theme',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Select the default theme for all visitors & users',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: CRMBreakpoints.adaptiveWidth(context, 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final theme in themeManager.availableThemes) ...[
                      InkWell(
                        onTap: () {
                          setDialogState(() {
                            selectedThemeId = theme.id;
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: selectedThemeId == theme.id
                                ? primaryColor.withValues(alpha: isDark ? 0.15 : 0.08)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selectedThemeId == theme.id
                                  ? primaryColor
                                  : (isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2)),
                              width: selectedThemeId == theme.id ? 1.5 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Radio<String>(
                                value: theme.id,
                                groupValue: selectedThemeId,
                                activeColor: primaryColor,
                                onChanged: (val) {
                                  if (val != null) {
                                    setDialogState(() => selectedThemeId = val);
                                  }
                                },
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          theme.name,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                            color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                                          ),
                                        ),
                                        if (themeManager.isSystemDefault(theme.id)) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF159B73).withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text(
                                              'CURRENT DEFAULT',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF159B73),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      theme.description,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  for (int i = 0; i < theme.previewColors.length.clamp(0, 4); i++)
                                    Container(
                                      width: 14,
                                      height: 14,
                                      margin: const EdgeInsets.only(left: 3),
                                      decoration: BoxDecoration(
                                        color: theme.previewColors[i],
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    await themeManager.setSystemDefaultTheme(selectedThemeId);
                    if (dialogCtx.mounted) {
                      Navigator.of(dialogCtx).pop();
                    }
                    if (context.mounted) {
                      final selectedPreset = AppThemePresets.getById(selectedThemeId);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Theme "${selectedPreset.name}" is now set as the system default!'),
                          backgroundColor: const Color(0xFF159B73),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.star_rounded, size: 16),
                  label: const Text(
                    'Make it as Default',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showUserDropdown(BuildContext buttonContext) {
    final themeManager = ThemeManager();
    final isDark = themeManager.isDarkMode;
    final primaryColor = themeManager.primaryColor;
    final renderBox = buttonContext.findRenderObject() as RenderBox?;
    final offset = renderBox?.localToGlobal(Offset.zero) ?? Offset.zero;
    final size = renderBox?.size ?? Size.zero;

    final router = GoRouter.of(buttonContext);
    final authBloc = buttonContext.read<AuthBloc>();
    final isSuperAdmin = widget.userRole.toLowerCase().contains('admin');

    showMenu<void>(
      context: buttonContext,
      position: RelativeRect.fromLTRB(
        offset.dx,
        offset.dy + size.height + 8,
        offset.dx + size.width,
        0,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
          width: 1,
        ),
      ),
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      elevation: 8,
      items: <PopupMenuEntry<void>>[
        // 1. User Header Details
        PopupMenuItem<void>(
          enabled: false,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: primaryColor.withValues(alpha: 0.15),
                child: Text(
                  widget.userName.isNotEmpty
                      ? widget.userName
                          .trim()
                          .split(' ')
                          .map((e) => e.isNotEmpty ? e[0] : '')
                          .take(2)
                          .join()
                          .toUpperCase()
                      : 'SA',
                  style: TextStyle(
                    color: primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.userName.isNotEmpty ? widget.userName : 'Super Administrator',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      widget.userRole.isNotEmpty ? widget.userRole : 'Super Admin',
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),

        // 2. Default Theme Selector (Super Admin Provision)
        if (isSuperAdmin) ...[
          PopupMenuItem<void>(
            onTap: () {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _showSetDefaultThemeDialog(buttonContext);
              });
            },
            child: Row(
              children: [
                Icon(Icons.palette_outlined, size: 18, color: primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Set Default Theme',
                        style: TextStyle(
                          color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        themeManager.defaultTheme.name,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'DEFAULT',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(height: 1),
        ],

        // 3. Dark mode
        PopupMenuItem<void>(
          enabled: RoleGuard.canAction(
            isDark ? 'page.settings.appearance.light' : 'page.settings.appearance.dark',
          ),
          onTap: () => ThemeManager().toggleTheme(),
          child: Row(
            children: [
              Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                size: 18,
                color: isDark ? const Color(0xFFF59E0B) : const Color(0xFF68738A),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Dark mode',
                  style: TextStyle(
                    color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                    fontSize: 13,
                  ),
                ),
              ),
              Icon(
                isDark ? Icons.toggle_on_rounded : Icons.toggle_off_outlined,
                size: 28,
                color: isDark ? ShellTokens.green2 : const Color(0xFF9CA3AF),
              ),
            ],
          ),
        ),

        PopupMenuItem<void>(
          onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (buttonContext.mounted) router.go('/profile');
          }),
          child: Row(
            children: [
              Icon(Icons.person_outline_rounded, size: 18, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A)),
              const SizedBox(width: 10),
              Text('My profile', style: TextStyle(color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D), fontSize: 13)),
            ],
          ),
        ),
        PopupMenuItem<void>(
          onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (buttonContext.mounted) router.go('/settings');
          }),
          child: Row(
            children: [
              Icon(Icons.settings_outlined, size: 18, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A)),
              const SizedBox(width: 10),
              Text('Settings', style: TextStyle(color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D), fontSize: 13)),
            ],
          ),
        ),
        PopupMenuItem<void>(
          onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (buttonContext.mounted) router.go('/support');
          }),
          child: Row(
            children: [
              Icon(Icons.support_agent_rounded, size: 18, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A)),
              const SizedBox(width: 10),
              Text('Help & support', style: TextStyle(color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D), fontSize: 13)),
            ],
          ),
        ),

        const PopupMenuDivider(height: 1),

        PopupMenuItem<void>(
          onTap: () {
            if (widget.onLogout != null) {
              widget.onLogout!();
            } else {
              authBloc.add(LogoutRequested());
            }
          },
          child: const Row(
            children: [
              Icon(Icons.logout_rounded, size: 18, color: Color(0xFFEF4444)),
              SizedBox(width: 10),
              Text(
                'Log out',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _wrapMobileSafeBar({
    required bool isDark,
    required Widget child,
  }) {
    return Material(
      color: isDark ? const Color(0xFF0F172A) : Colors.white,
      child: SafeArea(bottom: false, child: child),
    );
  }

  Widget _headerIconButton({
    required VoidCallback? onPressed,
    required Widget icon,
    required String tooltip,
    required bool compact,
    double splashRadius = 22,
  }) {
    return IconButton(
      onPressed: onPressed,
      icon: icon,
      tooltip: tooltip,
      splashRadius: compact ? 18 : splashRadius,
      padding: compact ? EdgeInsets.zero : const EdgeInsets.all(8),
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      constraints: compact
          ? const BoxConstraints.tightFor(width: 40, height: 40)
          : const BoxConstraints(minWidth: 48, minHeight: 48),
      style: compact
          ? IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(40, 40),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            )
          : null,
    );
  }

  /// HTML `.hbtn` + `.hbadge` chrome.
  Widget _shellIconBtn({
    required BuildContext context,
    required bool isMobile,
    required bool isDark,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
    int badgeCount = 0,
    Color badgeColor = const Color(0xFFEF4444),
  }) {
    final size = isMobile ? 36.0 : 38.0;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: ShellTokens.topbarBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ShellTokens.line(context)),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: isDark ? const Color(0xFFC4CCDB) : const Color(0xFF374151),
                ),
              ),
              if (badgeCount > 0)
                Positioned(
                  top: -5,
                  right: -5,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        height: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();
    final isDark = themeManager.isDarkMode;
    final primaryColor = themeManager.primaryColor;
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 768;
    final bool isSmallMobile = screenWidth < 600;
    final bool isTablet = screenWidth >= 768 && screenWidth < 1024;

    final initials = widget.userName.isNotEmpty
        ? widget.userName
            .trim()
            .split(' ')
            .map((e) => e.isNotEmpty ? e[0] : '')
            .take(2)
            .join()
            .toUpperCase()
        : 'SA';

    // Collapsed or expanded search view on small mobile screens
    if (isSmallMobile && _isSearchExpanded) {
      return _wrapMobileSafeBar(
        isDark: isDark,
        child: Container(
          height: 56,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            border: Border(
              bottom: BorderSide(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
                width: 1,
              ),
            ),
          ),
          child: Row(
            children: [
              _headerIconButton(
                compact: true,
                tooltip: 'Back',
                onPressed: () {
                  setState(() => _isSearchExpanded = false);
                },
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                  size: 22,
                ),
              ),
              Expanded(
                child: widget.searchLayerLink != null
                    ? CompositedTransformTarget(
                        link: widget.searchLayerLink!,
                        child: AiSearchField(
                          controller: widget.searchController,
                          focusNode: widget.searchFocusNode,
                          onChanged: widget.onSearchChanged,
                          onSubmitted: widget.onSearchSubmitted,
                          onOpened: widget.onSearchOpened,
                          onClear: widget.onSearchCleared,
                          dense: true,
                          autofocus: true,
                        ),
                      )
                    : AiSearchField(
                        controller: widget.searchController,
                        focusNode: widget.searchFocusNode,
                        onChanged: widget.onSearchChanged,
                        onSubmitted: widget.onSearchSubmitted,
                        onOpened: widget.onSearchOpened,
                        onClear: widget.onSearchCleared,
                        dense: true,
                        autofocus: true,
                      ),
              ),
              if (widget.searchController != null && widget.searchController!.text.isNotEmpty)
                _headerIconButton(
                  compact: true,
                  tooltip: 'Clear',
                  onPressed: () => widget.onSearchCleared?.call(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
                    size: 20,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final bar = Container(
      height: isMobile ? 56 : 64,
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 6 : 24),
      decoration: BoxDecoration(
        color: ShellTokens.topbarBg(context),
        border: Border(
          bottom: BorderSide(
            color: ShellTokens.line(context),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // ── Sidebar Toggle ─────────────────────────────────
          _headerIconButton(
            compact: isMobile,
            onPressed: widget.onToggleSidebar,
            icon: Icon(
              Icons.menu_rounded,
              color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
              size: isMobile ? 22 : 24,
            ),
            tooltip: 'Toggle Menu',
            splashRadius: 22,
          ),
          SizedBox(width: isMobile ? 2 : 6),

          // Brand name on mobile when search is collapsed
          if (isSmallMobile) ...[
            Expanded(
              child: Text(
                'PropKart',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: primaryColor,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            _headerIconButton(
              compact: true,
              icon: Icon(
                Icons.auto_awesome_rounded,
                color: isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E),
                size: 22,
              ),
              onPressed: () {
                setState(() => _isSearchExpanded = true);
                widget.onSearchOpened?.call();
              },
              tooltip: 'AI Search',
            ),
          ] else ...[
            // ── Search Bar on Tablet/Desktop ─────────────────────
            Expanded(
              child: widget.searchLayerLink != null
                  ? CompositedTransformTarget(
                      link: widget.searchLayerLink!,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: AiSearchField(
                          controller: widget.searchController,
                          focusNode: widget.searchFocusNode,
                          onChanged: widget.onSearchChanged,
                          onSubmitted: widget.onSearchSubmitted,
                          onOpened: widget.onSearchOpened,
                          onClear: widget.onSearchCleared,
                        ),
                      ),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: AiSearchField(
                        controller: widget.searchController,
                        focusNode: widget.searchFocusNode,
                        onChanged: widget.onSearchChanged,
                        onSubmitted: widget.onSearchSubmitted,
                        onOpened: widget.onSearchOpened,
                        onClear: widget.onSearchCleared,
                      ),
                    ),
            ),
            SizedBox(width: isMobile ? 6 : 12),
          ],

          // ── Right Side Actions ─────────────────────────────
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Telecaller 2-State Availability Switch (ACTIVE / INACTIVE)
              if (RoleGuard.isTelecaller(widget.userRole) || RoleGuard.isSales(widget.userRole)) ...[
                TelecallerAvailabilityToggle(
                  compact: isMobile,
                  isReadOnly: RoleGuard.isSales(widget.userRole),
                  showTimer: !RoleGuard.isSales(widget.userRole),
                ),
                const SizedBox(width: 8),
              ],
              if (!isMobile) ...[
                Builder(
                  builder: (btnContext) => Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onQuickAdd ?? () => _showQuickAddModal(btnContext),
                      borderRadius: BorderRadius.circular(10),
                        child: Ink(
                        height: 38,
                        padding: const EdgeInsets.only(left: 12, right: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          // Solid fill (avoids Flutter-web Skia gradient shader spam).
                          color: const Color(0xFF059669),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF059669).withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded, color: Colors.white, size: 18),
                            SizedBox(width: 6),
                            Text(
                              'Create',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(width: 6),
                            SizedBox(
                              height: 16,
                              child: VerticalDivider(
                                width: 12,
                                thickness: 1,
                                color: Color(0x4DFFFFFF),
                              ),
                            ),
                            Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],

              // Notifications with Badge
              _shellIconBtn(
                context: context,
                isMobile: isMobile,
                isDark: isDark,
                tooltip: 'Notifications',
                icon: Icons.notifications_none_rounded,
                badgeCount: widget.unreadNotifications,
                badgeColor: const Color(0xFFEF4444),
                onPressed: widget.onNotificationsTap ??
                    () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Notifications panel'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
              ),
              const SizedBox(width: 8),

              // Messages with Badge → HTML-style preview, then inbox
              Builder(
                builder: (msgCtx) => _shellIconBtn(
                  context: context,
                  isMobile: isMobile,
                  isDark: isDark,
                  tooltip: 'Messages',
                  icon: Icons.chat_bubble_outline_rounded,
                  badgeCount: widget.unreadMessages,
                  badgeColor: const Color(0xFF10B981),
                  onPressed: () {
                    if (widget.onMessagesTap != null && isMobile) {
                      widget.onMessagesTap!();
                    } else {
                      _showMessagesPreview(msgCtx);
                    }
                  },
                ),
              ),
              SizedBox(width: isMobile ? 2 : 8),

              // Divider before Profile
              if (!isMobile)
                Container(
                  height: 28,
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  color: ShellTokens.line(context),
                ),

              // Super Admin Profile Toggle (Slides down logout menu)
              Builder(
                builder: (buttonContext) => InkWell(
                  onTap: () => _showUserDropdown(buttonContext),
                  borderRadius: BorderRadius.circular(20),
                  hoverColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F4F9),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 2 : 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: isMobile ? 15 : 16,
                          backgroundColor: const Color(0xFFD1FAE5),
                          child: Text(
                            initials,
                            style: TextStyle(
                              color: ShellTokens.green,
                              fontWeight: FontWeight.w700,
                              fontSize: isMobile ? 11 : 12,
                            ),
                          ),
                        ),
                        if (!isMobile && !isTablet) ...[
                          const SizedBox(width: 8),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.userName.isNotEmpty ? widget.userName : 'Propkart Admin',
                                style: TextStyle(
                                  color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                widget.userRole.isNotEmpty ? widget.userRole : 'Super Admin',
                                style: TextStyle(
                                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
            ),
          ),
        ],
      ),
    );

    if (isMobile) {
      return _wrapMobileSafeBar(isDark: isDark, child: bar);
    }
    return bar;
  }

  void _showQuickAddModal(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;

    final RenderBox? button = context.findRenderObject() as RenderBox?;
    final RenderBox? overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;

    RelativeRect position;
    if (button != null && overlay != null) {
      final buttonOrigin = button.localToGlobal(Offset.zero, ancestor: overlay);
      final buttonSize = button.size;
      position = RelativeRect.fromRect(
        Rect.fromPoints(
          buttonOrigin + Offset(0, buttonSize.height + 6),
          buttonOrigin + Offset(buttonSize.width, buttonSize.height + 6),
        ),
        Offset.zero & overlay.size,
      );
    } else {
      position = const RelativeRect.fromLTRB(100, 80, 20, 0);
    }

    PopupMenuItem<String> item({
      required String value,
      required IconData icon,
      required Color iconBg,
      required Color iconColor,
      required String title,
      required String subtitle,
      String? kbd,
    }) {
      return PopupMenuItem<String>(
        value: value,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: iconColor, size: 16),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                      color: isDark ? const Color(0xFFE6EAF3) : const Color(0xFF111827),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? const Color(0xFF949EB4) : const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            if (kbd != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  border: Border.all(color: ShellTokens.line(context)),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  kbd,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isDark ? const Color(0xFF949EB4) : const Color(0xFF6B7280),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    showMenu<String>(
      context: context,
      position: position,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: ShellTokens.line(context)),
      ),
      color: ShellTokens.topbarBg(context),
      items: [
        item(
          value: 'requirement',
          icon: Icons.person_add_alt_1_rounded,
          iconBg: const Color(0xFFEFF6FF),
          iconColor: const Color(0xFF1D4ED8),
          title: 'New lead',
          subtitle: 'Capture a listing or requirement',
          kbd: 'L',
        ),
        item(
          value: 'property',
          icon: Icons.home_work_outlined,
          iconBg: ShellTokens.greenBg,
          iconColor: ShellTokens.green,
          title: 'Add property',
          subtitle: 'Create a rental or re-sale listing',
          kbd: 'P',
        ),
        item(
          value: 'followup',
          icon: Icons.event_available_rounded,
          iconBg: const Color(0xFFFFFBEB),
          iconColor: const Color(0xFFD97706),
          title: 'Schedule follow-up',
          subtitle: 'Follow-up or site visit on leads',
          kbd: 'F',
        ),
      ],
    ).then((value) {
      if (!context.mounted || value == null) return;
      final t = DateTime.now().millisecondsSinceEpoch.toString();
      if (value == 'property') {
        context.go('/properties?action=add&t=$t');
      } else if (value == 'requirement') {
        context.go('/requirements?action=add&t=$t');
      } else if (value == 'followup') {
        context.go('/requirements?tab=Follow-ups&t=$t');
      }
    });
  }

  Future<void> _showMessagesPreview(BuildContext buttonContext) async {
    final isDark = ThemeManager().isDarkMode;
    final box = buttonContext.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(buttonContext).context.findRenderObject() as RenderBox?;
    RelativeRect position = const RelativeRect.fromLTRB(100, 80, 20, 0);
    if (box != null && overlay != null) {
      final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
      final size = box.size;
      position = RelativeRect.fromRect(
        Rect.fromPoints(
          origin + Offset(size.width - 340, size.height + 10),
          origin + Offset(size.width, size.height + 10),
        ),
        Offset.zero & overlay.size,
      );
    }

    List<TeamChatUserModel> users = const [];
    try {
      users = await TeamMessagesService().getTeamUsers();
    } catch (_) {}
    if (!buttonContext.mounted) return;

    final preview = users.take(5).toList();

    await showMenu<String>(
      context: buttonContext,
      position: position,
      elevation: 16,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: ShellTokens.line(buttonContext)),
      ),
      color: ShellTokens.topbarBg(buttonContext),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          height: 44,
          child: Row(
            children: [
              Text(
                'Messages',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? const Color(0xFFE6EAF3) : const Color(0xFF111827),
                ),
              ),
              const Spacer(),
              Text(
                widget.unreadMessages > 0 ? '${widget.unreadMessages} unread' : 'All caught up',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: ShellTokens.greenOf(buttonContext),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        if (preview.isEmpty)
          const PopupMenuItem<String>(
            enabled: false,
            child: Text('No conversations yet', style: TextStyle(fontSize: 12.5)),
          )
        else
          for (final u in preview)
            PopupMenuItem<String>(
              value: 'user:${u.id}',
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: ShellTokens.greenBg,
                    child: Text(
                      (u.name.isNotEmpty ? u.name[0] : '?').toUpperCase(),
                      style: const TextStyle(
                        color: ShellTokens.green,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          u.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFFE6EAF3) : const Color(0xFF111827),
                          ),
                        ),
                        Text(
                          (u.lastMessage ?? (u.role.isNotEmpty ? u.role : 'Team')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? const Color(0xFF949EB4) : const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (u.unreadCount > 0)
                    Container(
                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ShellTokens.green2,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${u.unreadCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'inbox',
          child: Center(
            child: Text(
              'Open inbox',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: ShellTokens.greenOf(buttonContext),
              ),
            ),
          ),
        ),
      ],
    ).then((value) {
      if (!buttonContext.mounted || value == null) return;
      if (value == 'inbox') {
        buttonContext.go('/messages');
      } else if (value.startsWith('user:')) {
        final id = value.substring(5);
        buttonContext.go('/messages?userId=${Uri.encodeComponent(id)}');
      }
    });
  }
}

