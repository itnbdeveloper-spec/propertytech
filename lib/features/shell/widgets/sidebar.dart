import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/security/permission_matrix_service.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/theme/theme_manager.dart';
import '../../settings/services/page_control_service.dart';
import 'sidebar/sidebar_brand_header.dart';
import 'sidebar/sidebar_icons.dart';
import 'user_profile_card.dart';

/// Left application navigation sidebar (`.sidebar`) matching `index.html`:
/// `240px` expanded / `70px` collapsed, `.brand` with `'Propkart CRM'`,
/// duotone `.ni` SVG icons, `8px` item spacing, animated `Campaign` subnav,
/// and bottom `.side-user` profile card.
class ModernSidebar extends StatefulWidget {
  final String currentPath;
  final String userName;
  final String userEmail;
  final String userRole;
  final int leadsBadgeCount;
  final VoidCallback? onItemTapped;
  final bool isCollapsed;
  final double? customWidth;
  final bool Function(String route)? canViewRoute;
  final bool Function(String route)? isRouteUnderDev;

  const ModernSidebar({
    super.key,
    required this.currentPath,
    this.userName = 'User',
    this.userEmail = '',
    this.userRole = '',
    this.leadsBadgeCount = 0,
    this.onItemTapped,
    this.isCollapsed = false,
    this.customWidth,
    this.canViewRoute,
    this.isRouteUnderDev,
  });

  @override
  State<ModernSidebar> createState() => _ModernSidebarState();
}

class _ModernSidebarState extends State<ModernSidebar> {
  late bool _isCampaignExpanded;

  @override
  void initState() {
    super.initState();
    _isCampaignExpanded = widget.currentPath.startsWith('/campaign') ||
        widget.currentPath.startsWith('/integration');
  }

  @override
  void didUpdateWidget(covariant ModernSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentPath.startsWith('/campaign') ||
        widget.currentPath.startsWith('/integration')) {
      _isCampaignExpanded = true;
    }
  }

  void _navigateTo(BuildContext context, String route) {
    widget.onItemTapped?.call();
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final current = GoRouterState.of(context).matchedLocation;
    if (current != route) {
      router.go(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark ||
        ThemeManager().isDarkMode;
    final currentPath = widget.currentPath;
    final isCollapsed = widget.isCollapsed;
    final sidebarWidth = widget.customWidth ??
        (isCollapsed
            ? AppShellTokens.sidebarCollapsedWidth
            : AppShellTokens.sidebarExpandedWidth);

    final bg = isDark ? AppShellTokens.darkSidebarBg : AppShellTokens.lightSurface;
    final border = AppShellTokens.topbarBorder(isDark);

    final shellContent = Container(
      width: sidebarWidth,
      decoration: BoxDecoration(
        color: bg,
        border: Border(right: BorderSide(color: border, width: 1)),
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            isCollapsed ? 10 : 14,
            18,
            isCollapsed ? 10 : 14,
            12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Brand Lockup (.brand: 40x40 mark + Propkart CRM) ──
              SidebarBrandHeader(
                isCollapsed: isCollapsed,
                onTap: () => _navigateTo(context, '/dashboard'),
              ),
              const SizedBox(height: 30),

              // ── Scrollable Nav Items (.nav) ───────────────────────
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: (widget.canViewRoute != null &&
                          widget.isRouteUnderDev != null)
                      ? Builder(
                          builder: (context) {
                            final navEntries = _buildNavEntries(
                              context,
                              currentPath: currentPath,
                              isDark: isDark,
                            );
                            return ListView.separated(
                              padding: EdgeInsets.zero,
                              itemCount: navEntries.length,
                              separatorBuilder: (_, _) => const SizedBox(
                                height: AppShellTokens.sidebarNavGap,
                              ),
                              itemBuilder: (context, i) => navEntries[i],
                            );
                          },
                        )
                      : ListenableBuilder(
                          listenable: Listenable.merge([
                            PermissionMatrixService.instance,
                            PageControlService.instance,
                          ]),
                          builder: (context, _) {
                            final navEntries = _buildNavEntries(
                              context,
                              currentPath: currentPath,
                              isDark: isDark,
                            );
                            return ListView.separated(
                              padding: EdgeInsets.zero,
                              itemCount: navEntries.length,
                              separatorBuilder: (_, _) => const SizedBox(
                                height: AppShellTokens.sidebarNavGap,
                              ),
                              itemBuilder: (context, i) => navEntries[i],
                            );
                          },
                        ),
                ),
              ),

              const SizedBox(height: 10),

              // ── Bottom User Card (.side-user) ─────────────────────
              UserProfileCard(
                name: widget.userName,
                email: widget.userEmail,
                role: widget.userRole,
                isCollapsed: isCollapsed,
                isActive: currentPath.startsWith('/profile'),
              ),
            ],
          ),
        ),
      ),
    );

    return AppShellTokens.applyHeaderTypography(context, shellContent);
  }

  bool _canView(String route) =>
      widget.canViewRoute?.call(route) ??
      (widget.userRole.isEmpty ||
          RoleGuard.canViewPage(widget.userRole, route));

  bool _isUnderDev(String route) =>
      widget.isRouteUnderDev?.call(route) ??
      PageControlService.instance
          .isRouteUnderDevelopment(route, widget.userRole);

  List<Widget> _buildNavEntries(
    BuildContext context, {
    required String currentPath,
    required bool isDark,
  }) {
    final role = widget.userRole;
    final items = <Widget>[];

    void addItem({
      required String title,
      SidebarIconKind? iconKind,
      IconData? fallbackIcon,
      required String route,
      required bool isActive,
      int? badgeCount,
    }) {
      items.add(
        _SidebarNavItem(
          title: title,
          iconKind: iconKind,
          fallbackIcon: fallbackIcon,
          isActive: isActive,
          isCollapsed: widget.isCollapsed,
          isDark: isDark,
          isUnderDev: _isUnderDev(route),
          badgeCount: badgeCount,
          onTap: () => _navigateTo(context, route),
        ),
      );
    }

    if (_canView('/dashboard')) {
      addItem(
        title: 'Dashboard',
        iconKind: SidebarIconKind.dashboard,
        route: '/dashboard',
        isActive: currentPath.startsWith('/dashboard') || currentPath == '/',
      );
    }

    if (_canView('/properties')) {
      addItem(
        title: 'Properties',
        iconKind: SidebarIconKind.properties,
        route: '/properties',
        isActive: currentPath.startsWith('/properties'),
      );
    }

    if (RoleGuard.isTelecaller(role) &&
        (_canView('/telecaller/leads') || _canView('/campaign'))) {
      addItem(
        title: 'My Calling Leads',
        iconKind: SidebarIconKind.campaignLeads,
        route: '/campaign/leads',
        isActive: currentPath.startsWith('/campaign/leads') ||
            currentPath.startsWith('/telecaller/leads'),
      );
    }

    if (RoleGuard.isTelecaller(role) && _canView('/telecaller/callbacks')) {
      addItem(
        title: 'Callbacks',
        fallbackIcon: Icons.event_repeat,
        route: '/telecaller/callbacks',
        isActive: currentPath.startsWith('/telecaller/callbacks'),
      );
    }

    if (RoleGuard.isTelecaller(role) && _canView('/telecaller/cnr')) {
      addItem(
        title: 'CNR / Retry',
        fallbackIcon: Icons.phone_missed_outlined,
        route: '/telecaller/cnr',
        isActive: currentPath.startsWith('/telecaller/cnr'),
      );
    }

    if (_canView('/requirements')) {
      addItem(
        title: RoleGuard.isTelecaller(role) ? 'All Leads (Track)' : 'Leads',
        iconKind: SidebarIconKind.leads,
        route: '/requirements',
        isActive: currentPath.startsWith('/requirements'),
        badgeCount: widget.leadsBadgeCount > 0 ? widget.leadsBadgeCount : null,
      );
    }

    if (widget.canViewRoute != null
        ? _canView('/users')
        : (role.isEmpty ||
            (RoleGuard.canManageEmployees(role) && _canView('/users')))) {
      addItem(
        title: RoleGuard.isSuperAdmin(role) ? 'Users' : 'Employees',
        iconKind: SidebarIconKind.employees,
        route: '/users',
        isActive: currentPath.startsWith('/users'),
      );
    }

    if (widget.canViewRoute != null
        ? _canView('/reports')
        : (role.isEmpty ||
            (RoleGuard.canViewReports(role) && _canView('/reports')))) {
      addItem(
        title: 'Reports',
        iconKind: SidebarIconKind.reports,
        route: '/reports/leads/overall-business-insight',
        isActive: currentPath.startsWith('/reports'),
      );
    }

    if (!RoleGuard.isTelecaller(role) &&
        (widget.canViewRoute != null
            ? _canView('/campaign')
            : (role.isEmpty ||
                (RoleGuard.canAccessCampaign(role) && _canView('/campaign'))))) {
      items.add(
        _SidebarCampaignGroup(
          currentPath: currentPath,
          userRole: role,
          isCollapsed: widget.isCollapsed,
          isExpanded: _isCampaignExpanded,
          isDark: isDark,
          canViewRoute: _canView,
          isRouteUnderDev: _isUnderDev,
          onToggleExpanded: () =>
              setState(() => _isCampaignExpanded = !_isCampaignExpanded),
          onNavigate: (route) => _navigateTo(context, route),
        ),
      );
    }

    if ((RoleGuard.isAdmin(role) || RoleGuard.isSuperAdmin(role)) &&
        _canView('/admin/lead-allocation')) {
      addItem(
        title: 'Lead Allocation',
        iconKind: SidebarIconKind.leadAllocation,
        route: '/admin/lead-allocation',
        isActive: currentPath.startsWith('/admin/lead-allocation'),
      );
    }

    if (_canView('/library')) {
      addItem(
        title: 'Library',
        iconKind: SidebarIconKind.library,
        route: '/library',
        isActive: currentPath.startsWith('/library'),
      );
    }

    if (_canView('/settings')) {
      addItem(
        title: 'Settings',
        iconKind: SidebarIconKind.settings,
        route: '/settings',
        isActive: currentPath == '/settings',
      );
    }

    if (RoleGuard.isSuperAdmin(role)) {
      addItem(
        title: 'Permission Matrix',
        fallbackIcon: Icons.security_rounded,
        route: '/admin/permissions',
        isActive: currentPath.startsWith('/admin/permissions'),
      );
      addItem(
        title: 'Tier Plans Studio',
        fallbackIcon: Icons.workspace_premium_rounded,
        route: '/admin/plans',
        isActive: currentPath.startsWith('/admin/plans'),
      );
      addItem(
        title: 'Broker Workspaces',
        fallbackIcon: Icons.domain_rounded,
        route: '/admin/brokers',
        isActive: currentPath.startsWith('/admin/brokers'),
      );
      addItem(
        title: 'Super Admin Metrics',
        fallbackIcon: Icons.insights_outlined,
        route: '/reports/leads/super-admin-metrics',
        isActive: currentPath.startsWith('/reports/leads/super-admin-metrics'),
      );
      addItem(
        title: 'Audit Logs',
        fallbackIcon: Icons.history_rounded,
        route: '/settings/audit-logs',
        isActive: currentPath.startsWith('/settings/audit-logs'),
      );
    }

    if (_canView('/support')) {
      addItem(
        title: 'Support',
        iconKind: SidebarIconKind.support,
        route: '/support',
        isActive: currentPath == '/support',
      );
    }

    if (RoleGuard.isSuperAdmin(role)) {
      addItem(
        title: 'Issue Management',
        fallbackIcon: Icons.admin_panel_settings_outlined,
        route: '/admin/support',
        isActive: currentPath.startsWith('/admin/support'),
      );
    }

    if (_canView('/bin')) {
      addItem(
        title: 'Recycle Bin',
        iconKind: SidebarIconKind.recycleBin,
        route: '/bin',
        isActive: currentPath.startsWith('/bin'),
      );
    }

    return items;
  }
}

class _SidebarNavItem extends StatefulWidget {
  final String title;
  final SidebarIconKind? iconKind;
  final IconData? fallbackIcon;
  final bool isActive;
  final bool isCollapsed;
  final bool isDark;
  final bool isUnderDev;
  final int? badgeCount;
  final bool isSubItem;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.title,
    this.iconKind,
    this.fallbackIcon,
    required this.isActive,
    required this.isCollapsed,
    required this.isDark,
    this.isUnderDev = false,
    this.badgeCount,
    this.isSubItem = false,
    required this.onTap,
  });

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final activeColor =
        isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final idleTextColor =
        isDark ? AppShellTokens.darkInk.withValues(alpha: 0.85) : AppShellTokens.lightInk2;
    final idleIconColor =
        isDark ? AppShellTokens.darkMuted : AppShellTokens.lightInk2;

    final Color fgColor;
    if (widget.isUnderDev && !widget.isActive) {
      fgColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    } else if (widget.isActive) {
      fgColor = activeColor;
    } else {
      fgColor = idleTextColor;
    }

    final Color iconColor;
    if (widget.isUnderDev && !widget.isActive) {
      iconColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    } else if (widget.isActive) {
      iconColor = activeColor;
    } else if (_hovered) {
      iconColor = AppShellTokens.textPrimary(isDark);
    } else {
      iconColor = idleIconColor;
    }

    final fillOpacity = widget.isActive ? 0.28 : (_hovered ? 0.20 : 0.12);
    final iconSize = widget.isSubItem
        ? AppShellTokens.sidebarSubIconSize
        : AppShellTokens.sidebarIconSize;

    final Widget iconWidget = widget.iconKind != null
        ? SidebarDuotoneIcon(
            kind: widget.iconKind!,
            color: iconColor,
            size: iconSize,
            fillOpacity: fillOpacity,
            hovered: _hovered,
          )
        : AnimatedScale(
            scale: _hovered ? 1.06 : 1.0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              widget.fallbackIcon ?? Icons.circle_outlined,
              size: iconSize,
              color: iconColor,
            ),
          );

    final BoxDecoration boxDecoration;
    if (widget.isActive) {
      if (isDark) {
        boxDecoration = BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              AppShellTokens.emerald2.withValues(alpha: 0.18),
              AppShellTokens.emerald2.withValues(alpha: 0.06),
            ],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border(
            left: BorderSide(color: AppShellTokens.emerald2, width: 2),
          ),
        );
      } else {
        boxDecoration = BoxDecoration(
          color: AppShellTokens.emeraldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppShellTokens.emeraldLine, width: 1),
        );
      }
    } else {
      boxDecoration = BoxDecoration(
        color: _hovered ? AppShellTokens.softBg(isDark) : Colors.transparent,
        borderRadius: BorderRadius.circular(widget.isSubItem ? 8 : 10),
        border: widget.isUnderDev
            ? Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                width: 1,
              )
            : null,
      );
    }

    if (widget.isCollapsed) {
      return Center(
        child: Tooltip(
          message: widget.isUnderDev
              ? '${widget.title} (Under Development)'
              : widget.title,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 44,
                  height: AppShellTokens.sidebarNavItemHeight,
                  decoration: boxDecoration,
                  alignment: Alignment.center,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      iconWidget,
                      if (widget.isUnderDev ||
                          (widget.badgeCount != null && widget.badgeCount! > 0))
                        Positioned(
                          top: -3,
                          right: -4,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: widget.isUnderDev
                                  ? const Color(0xFFF59E0B)
                                  : AppShellTokens.emerald2,
                              shape: BoxShape.circle,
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
      );
    }

    final height = widget.isSubItem
        ? AppShellTokens.sidebarSubNavItemHeight
        : AppShellTokens.sidebarNavItemHeight;
    final horizontalPad = widget.isSubItem ? 10.0 : 14.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.isSubItem ? 8 : 10),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(widget.isSubItem ? 8 : 10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: height,
            padding: EdgeInsets.symmetric(horizontal: horizontalPad),
            decoration: boxDecoration,
            child: Row(
              children: [
                iconWidget,
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      color: fgColor,
                      fontSize: widget.isSubItem ? 13.0 : 13.5,
                      fontWeight:
                          widget.isActive ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: -0.1,
                    ),
                  ),
                ),
                if (widget.isUnderDev)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      'Under Dev',
                      style: AppShellTokens.inter(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFD97706),
                      ),
                    ),
                  ),
                if (widget.isActive)
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: AppShellTokens.emerald2,
                      shape: BoxShape.circle,
                    ),
                  )
                else if (widget.badgeCount != null && widget.badgeCount! > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppShellTokens.emerald2,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${widget.badgeCount}',
                      style: AppShellTokens.inter(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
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

class _SidebarCampaignGroup extends StatefulWidget {
  final String currentPath;
  final String userRole;
  final bool isCollapsed;
  final bool isExpanded;
  final bool isDark;
  final bool Function(String route) canViewRoute;
  final bool Function(String route) isRouteUnderDev;
  final VoidCallback onToggleExpanded;
  final ValueChanged<String> onNavigate;

  const _SidebarCampaignGroup({
    required this.currentPath,
    required this.userRole,
    required this.isCollapsed,
    required this.isExpanded,
    required this.isDark,
    required this.canViewRoute,
    required this.isRouteUnderDev,
    required this.onToggleExpanded,
    required this.onNavigate,
  });

  @override
  State<_SidebarCampaignGroup> createState() => _SidebarCampaignGroupState();
}

class _SidebarCampaignGroupState extends State<_SidebarCampaignGroup>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  late final AnimationController _subController;
  late final Animation<double> _heightAnim;
  late final Animation<double> _opacityAnim;

  @override
  void initState() {
    super.initState();
    _subController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: widget.isExpanded ? 1.0 : 0.0,
    );
    _heightAnim = CurvedAnimation(
      parent: _subController,
      curve: Curves.ease,
    );
    _opacityAnim = CurvedAnimation(
      parent: _subController,
      curve: const Interval(0.0, 0.72, curve: Curves.ease),
    );
  }

  @override
  void didUpdateWidget(covariant _SidebarCampaignGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded != oldWidget.isExpanded) {
      if (widget.isExpanded) {
        _subController.forward();
      } else {
        _subController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _subController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final hasActiveChild = widget.currentPath.startsWith('/campaign') ||
        widget.currentPath.startsWith('/integration');
    final isConnectionsActive =
        widget.currentPath.startsWith('/campaign/connections');
    final isSourcesActive = widget.currentPath.startsWith('/campaign/sources') ||
        widget.currentPath.startsWith('/campaign/meta') ||
        widget.currentPath.startsWith('/campaign/housing') ||
        widget.currentPath.startsWith('/campaign/portal-leads') ||
        widget.currentPath.startsWith('/campaign/leads');

    final isAnyCampaignUnderDev =
        widget.isRouteUnderDev('/campaign/connections') ||
        widget.isRouteUnderDev('/campaign/meta') ||
        widget.isRouteUnderDev('/campaign/housing');

    final activeColor =
        isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final parentFg = hasActiveChild
        ? activeColor
        : (isDark
            ? AppShellTokens.darkInk.withValues(alpha: 0.85)
            : AppShellTokens.lightInk2);
    final fillOpacity = hasActiveChild ? 0.28 : (_hovered ? 0.20 : 0.12);

    if (widget.isCollapsed) {
      return _SidebarNavItem(
        title: 'Campaign',
        iconKind: SidebarIconKind.campaign,
        isActive: hasActiveChild,
        isCollapsed: true,
        isDark: isDark,
        isUnderDev: isAnyCampaignUnderDev,
        onTap: () {
          if (!hasActiveChild) {
            widget.onNavigate('/campaign/connections');
          }
        },
      );
    }

    final showConnections = widget.canViewRoute('/campaign/connections');
    final showSources = widget.canViewRoute('/campaign/sources');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: widget.onToggleExpanded,
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: AppShellTokens.sidebarNavItemHeight,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: _hovered
                      ? AppShellTokens.softBg(isDark)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    SidebarDuotoneIcon(
                      kind: SidebarIconKind.campaign,
                      color: hasActiveChild
                          ? activeColor
                          : (_hovered
                              ? AppShellTokens.textPrimary(isDark)
                              : (isDark
                                  ? AppShellTokens.darkMuted
                                  : AppShellTokens.lightInk2)),
                      size: AppShellTokens.sidebarIconSize,
                      fillOpacity: fillOpacity,
                      hovered: _hovered,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Campaign',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          color: parentFg,
                          fontSize: 13.5,
                          fontWeight:
                              hasActiveChild ? FontWeight.w600 : FontWeight.w500,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                    if (isAnyCampaignUnderDev)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          'Under Dev',
                          style: AppShellTokens.inter(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFD97706),
                          ),
                        ),
                      ),
                    AnimatedRotation(
                      turns: widget.isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 17,
                        color: hasActiveChild
                            ? activeColor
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
        AnimatedBuilder(
          animation: _subController,
          builder: (context, child) {
            if (_subController.isDismissed ||
                (!showConnections && !showSources)) {
              return const SizedBox.shrink();
            }
            return ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: _heightAnim.value,
                child: Opacity(
                  opacity: _opacityAnim.value,
                  child: child,
                ),
              ),
            );
          },
          child: Container(
            margin: const EdgeInsets.only(left: 24, top: 4),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: AppShellTokens.topbarBorder(isDark),
                  width: 1,
                ),
              ),
            ),
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showConnections)
                  _SidebarNavItem(
                    title: 'Connections',
                    iconKind: SidebarIconKind.connections,
                    isActive: isConnectionsActive,
                    isCollapsed: false,
                    isDark: isDark,
                    isSubItem: true,
                    isUnderDev: widget.isRouteUnderDev(
                      '/campaign/connections',
                    ),
                    onTap: () => widget.onNavigate('/campaign/connections'),
                  ),
                if (showConnections && showSources) const SizedBox(height: 2),
                if (showSources)
                  _SidebarNavItem(
                    title: 'Sources',
                    iconKind: SidebarIconKind.sources,
                    isActive: isSourcesActive,
                    isCollapsed: false,
                    isDark: isDark,
                    isSubItem: true,
                    isUnderDev: widget.isRouteUnderDev('/campaign/meta') ||
                        widget.isRouteUnderDev('/campaign/housing'),
                    onTap: () => widget.onNavigate('/campaign/sources'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
