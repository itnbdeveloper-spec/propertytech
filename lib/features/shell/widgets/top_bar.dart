import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/theme/theme_manager.dart';
import '../../search/widgets/ai_search_field.dart';
import '../../telecaller/widgets/telecaller_availability_toggle.dart';
import 'header/account_menu_button.dart';
import 'header/create_action_menu.dart';
import 'header/header_icon_badge_button.dart';
import 'header/header_icons.dart';
import 'header/header_popover_anchor.dart';
import 'header/keyboard_shortcuts_dialog.dart';
import 'header/notifications_popover.dart';
import 'header/sidebar_toggle_button.dart';

/// PropKart top application header (`.topbar`), composed from modular header
/// widgets (`SidebarToggleButton`, `AiSearchField`, `CreateActionMenu`,
/// `NotificationsActionMenu`, `HeaderIconBadgeButton`, and `AccountMenuButton`).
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
  final String userEmail;
  final bool isSidebarCollapsed;
  final bool isMessagesActive;
  final bool Function(String action)? canAction;
  final List<dynamic>? notifications;
  final bool isLoadingNotifications;
  final bool hasMoreNotifications;
  final VoidCallback? onNotificationsOpened;
  final VoidCallback? onLoadMoreNotifications;
  final VoidCallback? onViewAllNotifications;
  final ValueChanged<String>? onMarkNotificationRead;
  final VoidCallback? onMarkAllNotificationsRead;
  final ValueChanged<String>? onDeleteNotification;
  final ValueChanged<dynamic>? onNotificationTap;
  final bool? browserNotificationPermissionGranted;
  final Future<void> Function()? onRequestBrowserNotificationPermission;
  final TextEditingController? searchController;
  final FocusNode? searchFocusNode;
  final LayerLink? searchLayerLink;
  final ValueChanged<String>? onSearchChanged;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onSearchOpened;
  final VoidCallback? onSearchCleared;
  final String? currentRoute;
  final Object? searchTapGroupId;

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
    this.userEmail = '',
    this.isSidebarCollapsed = false,
    this.isMessagesActive = false,
    this.canAction,
    this.notifications,
    this.isLoadingNotifications = false,
    this.hasMoreNotifications = false,
    this.onNotificationsOpened,
    this.onLoadMoreNotifications,
    this.onViewAllNotifications,
    this.onMarkNotificationRead,
    this.onMarkAllNotificationsRead,
    this.onDeleteNotification,
    this.onNotificationTap,
    this.browserNotificationPermissionGranted,
    this.onRequestBrowserNotificationPermission,
    this.searchController,
    this.searchFocusNode,
    this.searchLayerLink,
    this.onSearchChanged,
    this.onSearchSubmitted,
    this.onSearchOpened,
    this.onSearchCleared,
    this.currentRoute,
    this.searchTapGroupId,
  });

  @override
  State<ModernTopBar> createState() => _ModernTopBarState();
}

class _ModernTopBarState extends State<ModernTopBar> {
  final HeaderMenuCoordinator _menuCoordinator = HeaderMenuCoordinator();
  bool _isSearchExpanded = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKey);
    _menuCoordinator.dispose();
    super.dispose();
  }

  bool _isEditingText() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    return focusContext.widget is EditableText ||
        focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _handleGlobalKey(KeyEvent event) {
    if (!mounted || event is! KeyDownEvent) return false;
    final key = event.logicalKey;
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final hasCtrlOrMeta = pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight);

    if (hasCtrlOrMeta && key == LogicalKeyboardKey.keyK) {
      _menuCoordinator.close();
      widget.searchFocusNode?.requestFocus();
      widget.onSearchOpened?.call();
      return true;
    }

    if (key == LogicalKeyboardKey.escape && _menuCoordinator.value != null) {
      _menuCoordinator.close();
      return true;
    }

    if (_isEditingText()) return false;

    if (key == LogicalKeyboardKey.slash) {
      _menuCoordinator.close();
      widget.searchFocusNode?.requestFocus();
      widget.onSearchOpened?.call();
      return true;
    }

    if (event.character == '?') {
      _menuCoordinator.close();
      KeyboardShortcutsDialog.show(context);
      return true;
    }

    return false;
  }

  Widget _wrapMobileSafeBar({
    required bool isDark,
    required Widget child,
  }) {
    return Material(
      color: isDark
          ? AppShellTokens.darkTopbarGlass
          : AppShellTokens.lightSurface,
      child: SafeArea(bottom: false, child: child),
    );
  }

  Widget _buildSearchField({bool dense = false, bool autofocus = false}) {
    final field = AiSearchField(
      controller: widget.searchController,
      focusNode: widget.searchFocusNode,
      onChanged: widget.onSearchChanged,
      onSubmitted: widget.onSearchSubmitted,
      onOpened: widget.onSearchOpened,
      onClear: widget.onSearchCleared,
      dense: dense,
      autofocus: autofocus,
      tapGroupId: widget.searchTapGroupId,
    );

    final Widget wrappedField = widget.searchLayerLink != null
        ? CompositedTransformTarget(
            link: widget.searchLayerLink!,
            child: field,
          )
        : field;

    if (dense) return wrappedField;

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppShellTokens.aiSearchMaxWidth,
        ),
        child: wrappedField,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();
    final isDark = Theme.of(context).brightness == Brightness.dark ||
        themeManager.isDarkMode;
    final primaryColor = themeManager.primaryColor;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 768;
    final isSmallMobile = screenWidth < 600;
    final isTablet = screenWidth >= 768 && screenWidth < 1024;

    if (isSmallMobile && _isSearchExpanded) {
      return AppShellTokens.applyHeaderTypography(
        context,
        _wrapMobileSafeBar(
          isDark: isDark,
          child: Container(
            height: AppShellTokens.mobileTopBarHeight,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: AppShellTokens.topbarBg(isDark),
              border: Border(
                bottom: BorderSide(
                  color: AppShellTokens.topbarBorder(isDark),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => setState(() => _isSearchExpanded = false),
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: AppShellTokens.textPrimary(isDark),
                    size: 22,
                  ),
                ),
                Expanded(
                  child: _buildSearchField(dense: true, autofocus: true),
                ),
                if (widget.searchController != null &&
                    widget.searchController!.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear',
                    onPressed: () => widget.onSearchCleared?.call(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppShellTokens.textMuted(isDark),
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final barContent = Container(
      height: isMobile
          ? AppShellTokens.mobileTopBarHeight
          : AppShellTokens.topBarHeight,
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isMobile
            ? AppShellTokens.topBarMobileHorizontalPadding
            : AppShellTokens.topBarHorizontalPadding,
      ),
      decoration: BoxDecoration(
        color: AppShellTokens.topbarBg(isDark),
        border: Border(
          bottom: BorderSide(
            color: AppShellTokens.topbarBorder(isDark),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          SidebarToggleButton(
            onPressed: widget.onToggleSidebar,
            isCollapsed: widget.isSidebarCollapsed,
            compact: isMobile,
          ),
          SizedBox(width: isMobile ? 4 : AppShellTokens.topBarGap),

          if (isSmallMobile) ...[
            Expanded(
              child: Text(
                'PropKart',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: primaryColor,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            IconButton(
              tooltip: 'AI Search',
              onPressed: () {
                setState(() => _isSearchExpanded = true);
                widget.onSearchOpened?.call();
              },
              icon: const AiSparkleIcon(size: 20),
            ),
          ] else ...[
            Expanded(child: _buildSearchField()),
            SizedBox(width: isMobile ? 8 : AppShellTokens.topBarGap),
          ],

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (RoleGuard.isTelecaller(widget.userRole) ||
                    RoleGuard.isSales(widget.userRole)) ...[
                  TelecallerAvailabilityToggle(
                    compact: isMobile,
                    isReadOnly: RoleGuard.isSales(widget.userRole),
                    showTimer: !RoleGuard.isSales(widget.userRole),
                  ),
                  const SizedBox(width: 10),
                ],
                if (!isMobile) ...[
                  CreateActionMenu(
                    coordinator: _menuCoordinator,
                    onQuickAddOverride: widget.onQuickAdd,
                  ),
                  const SizedBox(width: AppShellTokens.topActionsGap),
                ],
                if (!isMobile && widget.notifications != null)
                  NotificationsActionMenu(
                    coordinator: _menuCoordinator,
                    unreadCount: widget.unreadNotifications,
                    notifications: widget.notifications!,
                    isLoading: widget.isLoadingNotifications,
                    hasMore: widget.hasMoreNotifications,
                    compact: isMobile,
                    onOpened: widget.onNotificationsOpened,
                    onLoadMore: widget.onLoadMoreNotifications,
                    onViewAll: widget.onViewAllNotifications,
                    onMarkRead: widget.onMarkNotificationRead,
                    onMarkAllRead: widget.onMarkAllNotificationsRead,
                    onDelete: widget.onDeleteNotification,
                    onNotificationTap: widget.onNotificationTap,
                    browserPermissionGranted:
                        widget.browserNotificationPermissionGranted,
                    onRequestBrowserPermission:
                        widget.onRequestBrowserNotificationPermission,
                    navigationKey: widget.currentRoute,
                  )
                else
                  HeaderIconBadgeButton(
                    icon: Icons.notifications_none_rounded,
                    customIcon: HeaderBellIcon(
                      color: AppShellTokens.textSecondary(isDark),
                    ),
                    tooltip: 'Notifications',
                    badgeCount: widget.unreadNotifications,
                    badgeColor: AppShellTokens.badgeRed,
                    compact: isMobile,
                    animateBellOnUnread: true,
                    navigationKey: widget.currentRoute,
                    onPressed: () {
                      _menuCoordinator.close();
                      if (widget.onNotificationsTap != null) {
                        widget.onNotificationsTap!();
                      } else {
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          const SnackBar(
                            content: Text('Notifications panel'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      }
                    },
                  ),
                SizedBox(width: isMobile ? 6 : AppShellTokens.topActionsGap),
                HeaderIconBadgeButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  customIcon: HeaderMessagesIcon(
                    color: widget.isMessagesActive
                        ? (isDark
                            ? AppShellTokens.emeraldLightText
                            : AppShellTokens.emerald)
                        : AppShellTokens.textSecondary(isDark),
                  ),
                  tooltip: 'Messages',
                  badgeCount: widget.unreadMessages,
                  badgeColor: AppShellTokens.badgeGreen,
                  isActive: widget.isMessagesActive,
                  compact: isMobile,
                  onPressed: () {
                    _menuCoordinator.close();
                    if (widget.onMessagesTap != null) {
                      widget.onMessagesTap!();
                    } else {
                      GoRouter.maybeOf(context)?.go('/messages');
                    }
                  },
                ),
                if (!isMobile)
                  Container(
                    width: 1,
                    height: AppShellTokens.headerDividerHeight,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: AppShellTokens.topbarBorder(isDark),
                  )
                else
                  const SizedBox(width: 6),
                AccountMenuButton(
                  coordinator: _menuCoordinator,
                  userName: widget.userName,
                  userRole: widget.userRole,
                  userEmail: widget.userEmail,
                  compact: isMobile,
                  hideDetailsOnNarrow: isTablet,
                  onLogout: widget.onLogout,
                  canAction: widget.canAction,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final Widget headerSurface = isDark
        ? ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: barContent,
            ),
          )
        : barContent;

    final Widget wrapped = isMobile
        ? _wrapMobileSafeBar(isDark: isDark, child: headerSurface)
        : headerSurface;

    return AppShellTokens.applyHeaderTypography(context, wrapped);
  }
}
