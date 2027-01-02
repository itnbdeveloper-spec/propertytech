import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/theme_manager.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/security/role_guard.dart';
import '../bloc/campaign_connections_bloc.dart';
import '../models/campaign_connection_model.dart';
import '../services/portal_integrations_service.dart';

class CampaignSubshellHeader extends StatelessWidget {
  final String activeTab; // 'connections', 'leads', 'housing', 'meta'
  final Widget? trailing;

  const CampaignSubshellHeader({
    super.key,
    required this.activeTab,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();
    final isDark = themeManager.isDarkMode;
    final primaryColor = themeManager.primaryColor;
    final screenWidth = MediaQuery.of(context).size.width;
    final isCompact = screenWidth < 1100;
    final isTelecaller = RoleGuard.isTelecaller(RoleGuard.currentUser?.role);
    final title = isTelecaller ? 'My Calling Queue' : 'Campaign & Lead Automation';
    final subtitle = isTelecaller
        ? 'Inbound leads allocated to you · Filter by Property Listing & Requirement'
        : (activeTab.toLowerCase() == 'connections'
            ? 'Connect lead sources and property portals so new leads flow into PropKart automatically'
            : 'Multi-channel marketing automation, webhook integrations & lead pipelines');

    final normTab = activeTab.toLowerCase().trim();
    final showSourceBreadcrumb =
        !isTelecaller && normTab.isNotEmpty && normTab != 'connections' && normTab != 'sources';
    final breadcrumbSourceName = normTab == 'meta' || normTab == 'meta ads'
        ? 'Meta'
        : (normTab == 'housing' || normTab == 'housing.com'
            ? 'Housing'
            : activeTab);

    return Container(
      margin: EdgeInsets.only(bottom: isCompact ? CRMSpacing.s : CRMSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showSourceBreadcrumb) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => context.go('/campaign/sources'),
                    borderRadius: BorderRadius.circular(4),
                    child: Text(
                      'Sources',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: primaryColor,
                      ),
                    ),
                  ),
                  Text(
                    ' / $breadcrumbSourceName · campaign leads',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Top Row: Title + Trailing actions
          if (isCompact) ...[
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: screenWidth < 500 ? 20 : 24,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
                color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: screenWidth < 500 ? 12 : 13,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(height: 12),
              trailing!,
            ],
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                          color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14213D),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 12),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailing!,
                    ),
                  ),
                ],
              ],
            ),
          ],

          if (!isTelecaller) ...[
            const SizedBox(height: 16),

            // Dynamic Subshell Tab Switcher
            BlocBuilder<CampaignConnectionsBloc, CampaignConnectionsState>(
              bloc: CampaignConnectionsBloc()..add(const FetchCampaignConnectionsEvent(silent: true)),
              builder: (context, connState) {
                return FutureBuilder<List<Map<String, dynamic>>>(
                  future: PortalIntegrationsService().listCached(),
                  builder: (context, portalSnapshot) {
                final sourceTabs = _buildSourceTabs(
                  context,
                  connState.connections,
                  portalSnapshot.data ?? const [],
                );

                return _CampaignSubshellTabBar(
                  activeTab: activeTab,
                  isDark: isDark,
                  primaryColor: primaryColor,
                  sourceTabs: sourceTabs,
                  buildTabButton: ({
                    required title,
                    required icon,
                    required isActive,
                    required onTap,
                  }) =>
                      _buildTabButton(
                    context,
                    title: title,
                    icon: icon,
                    isActive: isActive,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    onTap: onTap,
                  ),
                );
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  List<_TabConfig> _buildSourceTabs(
    BuildContext context,
    List<CampaignConnectionModel> connections,
    List<Map<String, dynamic>> portals,
  ) {
    final normActive = activeTab.toLowerCase().trim();

    final List<_TabConfig> tabs = [
      _TabConfig(
        id: 'meta',
        title: 'Meta',
        icon: Icons.campaign_rounded,
        isActive: normActive == 'meta' || normActive == 'meta ads',
        onTap: () {
          if (normActive != 'meta' && normActive != 'meta ads') {
            context.go('/campaign/meta');
          }
        },
      ),
      _TabConfig(
        id: 'housing',
        title: 'Housing',
        icon: Icons.apartment_rounded,
        isActive: normActive == 'housing' || normActive == 'housing.com',
        onTap: () {
          if (normActive != 'housing' && normActive != 'housing.com') {
            context.go('/campaign/housing');
          }
        },
      ),
    ];

    for (final row in portals) {
      final id = row['id']?.toString() ?? '';
      final title = row['name']?.toString() ?? 'Portal';
      if (id.isEmpty) continue;
      tabs.add(
        _TabConfig(
          id: id,
          title: title,
          icon: Icons.hub_outlined,
          isActive: normActive == id.toLowerCase(),
          onTap: () {
            context.go('/campaign/portal-leads/$id');
          },
        ),
      );
    }

    // Check for any other dynamic connections configured that aren't Meta or Housing
    for (final conn in connections) {
      final pType = conn.providerType.toUpperCase();
      if (pType != 'HOUSING' && pType != 'META' && conn.isActive) {
        final id = conn.id;
        final title = conn.displayName;
        tabs.add(
          _TabConfig(
            id: id,
            title: title,
            icon: Icons.extension_rounded,
            isActive: normActive == id || normActive == title.toLowerCase(),
            onTap: () {
              context.go('/campaign/leads?source=${Uri.encodeComponent(conn.displayName)}');
            },
          ),
        );
      }
    }

    return tabs;
  }

  Widget _buildTabButton(
    BuildContext context, {
    required String title,
    required IconData icon,
    required bool isActive,
    required bool isDark,
    required Color primaryColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isActive
                ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
            border: isActive
                ? Border.all(
                    color: primaryColor.withValues(alpha: 0.35),
                    width: 1,
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive
                    ? primaryColor
                    : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
              ),
              const SizedBox(width: 7),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                  color: isActive
                      ? primaryColor
                      : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabConfig {
  final String id;
  final String title;
  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  _TabConfig({
    required this.id,
    required this.title,
    required this.icon,
    required this.isActive,
    required this.onTap,
  });
}

class _CampaignSubshellTabBar extends StatefulWidget {
  final String activeTab;
  final bool isDark;
  final Color primaryColor;
  final List<_TabConfig> sourceTabs;
  final Widget Function({
    required String title,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) buildTabButton;

  const _CampaignSubshellTabBar({
    required this.activeTab,
    required this.isDark,
    required this.primaryColor,
    required this.sourceTabs,
    required this.buildTabButton,
  });

  @override
  State<_CampaignSubshellTabBar> createState() =>
      _CampaignSubshellTabBarState();
}

class _CampaignSubshellTabBarState extends State<_CampaignSubshellTabBar> {
  final LayerLink _sourcesLink = LayerLink();
  OverlayEntry? _overlayEntry;
  Timer? _closeTimer;
  bool _triggerHovered = false;
  bool _menuHovered = false;

  @override
  void dispose() {
    _closeTimer?.cancel();
    _removeOverlay();
    super.dispose();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _scheduleClose() {
    _closeTimer?.cancel();
    _closeTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      if (!_triggerHovered && !_menuHovered) {
        _removeOverlay();
      }
    });
  }

  void _showOverlay() {
    _closeTimer?.cancel();
    if (_overlayEntry != null || widget.sourceTabs.isEmpty) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final panelBg =
            widget.isDark ? const Color(0xFF151C28) : Colors.white;
        final borderColor =
            widget.isDark ? const Color(0xFF263042) : const Color(0xFFE2E8F0);
        return Stack(
          children: [
            CompositedTransformFollower(
              link: _sourcesLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.centerRight,
              followerAnchor: Alignment.topLeft,
              offset: const Offset(8, -24),
              child: MouseRegion(
                onEnter: (_) {
                  _menuHovered = true;
                  _closeTimer?.cancel();
                },
                onExit: (_) {
                  _menuHovered = false;
                  _scheduleClose();
                },
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  builder: (context, t, child) => Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(-8 * (1 - t), 0),
                      child: child,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 170),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: panelBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                                alpha: widget.isDark ? 0.45 : 0.12),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: IntrinsicWidth(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: widget.sourceTabs.map((tab) {
                            return InkWell(
                              onTap: () {
                                _triggerHovered = false;
                                _menuHovered = false;
                                _removeOverlay();
                                tab.onTap();
                              },
                              borderRadius: BorderRadius.circular(8),
                              hoverColor: widget.isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : const Color(0xFFF1F5F9),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                  color: tab.isActive
                                      ? widget.primaryColor
                                          .withValues(alpha: 0.10)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      tab.icon,
                                      size: 16,
                                      color: tab.isActive
                                          ? widget.primaryColor
                                          : (widget.isDark
                                              ? const Color(0xFF94A3B8)
                                              : const Color(0xFF64748B)),
                                    ),
                                    const SizedBox(width: 9),
                                    Text(
                                      tab.title,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: tab.isActive
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: tab.isActive
                                            ? widget.primaryColor
                                            : (widget.isDark
                                                ? const Color(0xFFE2E8F0)
                                                : const Color(0xFF1E293B)),
                                      ),
                                    ),
                                  ],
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
          ],
        );
      },
    );
    overlay.insert(_overlayEntry!);
  }

  @override
  Widget build(BuildContext context) {
    final normActive = widget.activeTab.toLowerCase().trim();
    final isConnections = normActive == 'connections';
    final hasActiveSourceTab = widget.sourceTabs.any((t) => t.isActive);
    final isSources = normActive == 'sources' || hasActiveSourceTab;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: widget.isDark
              ? const Color(0xFF1E293B)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: widget.isDark
                ? const Color(0xFF334155)
                : const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: widget.buildTabButton(
                title: 'Connections',
                icon: Icons.hub_rounded,
                isActive: isConnections,
                onTap: () {
                  if (!isConnections) context.go('/campaign/connections');
                },
              ),
            ),
            CompositedTransformTarget(
              link: _sourcesLink,
              child: MouseRegion(
                onEnter: (_) {
                  _triggerHovered = true;
                  _showOverlay();
                },
                onExit: (_) {
                  _triggerHovered = false;
                  _scheduleClose();
                },
                child: widget.buildTabButton(
                  title: 'Sources',
                  icon: Icons.storage_rounded,
                  isActive: isSources,
                  onTap: () {
                    _removeOverlay();
                    if (normActive != 'sources') {
                      context.go('/campaign/sources');
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
