import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/api/dio_client.dart';
import '../../../core/security/role_guard.dart';
import '../widgets/employees_ui/employees_tokens.dart';
import '../widgets/employees_ui/employees_widgets.dart';

/// Employee / User organization tree and list directory matching `employee-tree.html`.
class UserTreeScreen extends StatefulWidget {
  const UserTreeScreen({super.key});

  @override
  State<UserTreeScreen> createState() => _UserTreeScreenState();
}

class _UserTreeScreenState extends State<UserTreeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TransformationController _transformController = TransformationController();
  Timer? _searchDebounce;

  bool _loading = true;
  bool _searching = false;
  String? _errorMessage;
  String _searchQuery = '';
  String _view = 'tree'; // 'tree' | 'list'
  double _scale = 1.0;

  // All users returned from /users (role-scoped by backend)
  List<_TreeUser> _allUsers = [];
  // Super Admin hierarchy
  _TreeUser? _superAdmin;
  List<_AdminBranch> _branches = [];
  List<_TreeUser> _unlinkedUsers = [];
  // Search matches (live API filtered when _searchQuery is non-empty)
  List<_TreeUser> _searchResults = [];

  bool get _isAdminView =>
      !RoleGuard.isSuperAdmin(RoleGuard.currentUser?.role);

  String get _orgTitle {
    final org = RoleGuard.currentUser?.organizationName?.trim() ?? '';
    return org.isNotEmpty ? org : 'NB PropertyTech';
  }

  @override
  void initState() {
    super.initState();
    _loadTree();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  String get _adminRootLabel {
    final name = RoleGuard.currentUser?.fullName.trim() ?? '';
    return name.isNotEmpty ? name : 'Admin';
  }

  bool _isAdminRole(String roleName) {
    final r = roleName.trim().toLowerCase();
    return r == 'admin' || r == 'super admin';
  }

  bool _isSalesRole(String roleName) {
    final r = roleName.trim().toLowerCase();
    return r == 'sales' || r == 'salesperson';
  }

  bool _isTelecallerRole(String roleName) {
    return roleName.trim().toLowerCase() == 'telecaller';
  }

  Future<void> _loadTree() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final response = await DioClient.dio.get(
        '/users',
        queryParameters: {'page': 1, 'limit': 200},
      );
      final data = response.data['data'] ?? response.data;
      final rawList = (data['users'] ?? data['items'] ?? data) as List<dynamic>;
      final users = rawList
          .whereType<Map<String, dynamic>>()
          .map(_TreeUser.fromJson)
          .toList();

      if (_isAdminView) {
        final employeesOnly =
            users.where((u) => !_isAdminRole(u.roleName)).toList();
        if (!mounted) return;
        setState(() {
          _allUsers = employeesOnly;
          _superAdmin = null;
          _branches = const [];
          _unlinkedUsers = const [];
          _loading = false;
        });
      } else {
        _TreeUser? superAdmin;
        final List<_TreeUser> admins = [];
        final List<_TreeUser> nonAdmins = [];

        for (final u in users) {
          final roleLower = u.roleName.toLowerCase();
          if (roleLower == 'super admin') {
            superAdmin ??= u;
          } else if (roleLower == 'admin') {
            admins.add(u);
          } else {
            nonAdmins.add(u);
          }
        }

        admins.sort((a, b) => a.fullName.compareTo(b.fullName));

        final Map<String, List<_TreeUser>> byParent = {};
        final Set<String> adminIds = admins.map((a) => a.id).toSet();
        final List<_TreeUser> unlinked = [];

        for (final u in nonAdmins) {
          final parentId = u.parentUserId;
          if (parentId != null && adminIds.contains(parentId)) {
            byParent.putIfAbsent(parentId, () => []).add(u);
          } else {
            unlinked.add(u);
          }
        }

        final branches = admins.map((admin) {
          final children = byParent[admin.id] ?? const <_TreeUser>[];
          final sales = children
              .where((c) => c.roleName.toLowerCase() == 'sales')
              .toList()
            ..sort((a, b) => a.fullName.compareTo(b.fullName));
          final telecallers = children
              .where((c) => c.roleName.toLowerCase() == 'telecaller')
              .toList()
            ..sort((a, b) => a.fullName.compareTo(b.fullName));
          final others = children
              .where(
                (c) =>
                    c.roleName.toLowerCase() != 'sales' &&
                    c.roleName.toLowerCase() != 'telecaller',
              )
              .toList()
            ..sort((a, b) => a.fullName.compareTo(b.fullName));
          return _AdminBranch(
            admin: admin,
            sales: sales,
            telecallers: telecallers,
            others: others,
          );
        }).toList();

        unlinked.sort((a, b) => a.fullName.compareTo(b.fullName));

        if (!mounted) return;
        setState(() {
          _allUsers = users;
          _superAdmin = superAdmin;
          _branches = branches;
          _unlinkedUsers = unlinked;
          _loading = false;
        });
      }

      if (_searchQuery.isNotEmpty) {
        await _fetchTreeSearch(_searchQuery);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load hierarchy data. Please try again.';
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    final trimmed = value.trim();
    _searchDebounce?.cancel();
    if (trimmed.isEmpty) {
      setState(() {
        _searchQuery = '';
        _searchResults = const [];
        _searching = false;
      });
      return;
    }

    setState(() {
      _searchQuery = trimmed;
      _searching = true;
    });

    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      _fetchTreeSearch(trimmed);
    });
  }

  Future<void> _fetchTreeSearch(String query) async {
    try {
      final response = await DioClient.dio.get(
        '/users',
        queryParameters: {'page': 1, 'limit': 200, 'search': query},
      );
      final data = response.data['data'] ?? response.data;
      final rawList = (data['users'] ?? data['items'] ?? data) as List<dynamic>;
      final parsed = rawList
          .whereType<Map<String, dynamic>>()
          .map(_TreeUser.fromJson)
          .toList();
      final results = _isAdminView
          ? parsed.where((u) => !_isAdminRole(u.roleName)).toList()
          : parsed;

      if (!mounted) return;
      if (_searchQuery != query) return;
      setState(() {
        _searchResults = results;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      final q = query.toLowerCase();
      setState(() {
        _searchResults = _allUsers.where((u) {
          return u.fullName.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q) ||
              (u.mobile ?? '').toLowerCase().contains(q) ||
              u.roleName.toLowerCase().contains(q);
        }).toList();
        _searching = false;
      });
    }
  }

  void _zoomBy(double delta) {
    final next = (_scale + delta).clamp(0.65, 1.5);
    setState(() {
      _scale = next;
      _transformController.value = Matrix4.diagonal3Values(next, next, 1.0);
    });
  }

  void _resetZoom() {
    setState(() {
      _scale = 1.0;
      _transformController.value = Matrix4.identity();
    });
  }

  List<_TreeUser> get _visibleUsers =>
      _searchQuery.isNotEmpty ? _searchResults : _allUsers;

  String _reportsToLabel(_TreeUser u) {
    final parentId = u.parentUserId;
    if (parentId != null && parentId.isNotEmpty) {
      final match = _allUsers.where((a) => a.id == parentId).firstOrNull;
      if (match != null) return match.fullName;
    }
    final r = u.roleName.toLowerCase();
    if (r == 'super admin') return '—';
    if (r == 'admin') return _superAdmin?.fullName ?? 'Platform Root';
    return _isAdminView ? '$_orgTitle ($_adminRootLabel)' : '—';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 720;

    return Scaffold(
      backgroundColor: EmTokens.pageBg(context),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          isMobile ? 16 : 24,
          isMobile ? 14 : 20,
          isMobile ? 16 : 24,
          28,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EmEntranceItem(index: 0, child: _buildBreadcrumb()),
            const SizedBox(height: 10),
            EmEntranceItem(index: 1, child: _buildPageHeader()),
            const SizedBox(height: 18),
            EmEntranceItem(index: 2, child: _buildKpiStrip()),
            const SizedBox(height: 18),
            EmEntranceItem(index: 3, child: _buildMainCard()),
          ],
        ),
      ),
    );
  }

  Widget _buildBreadcrumb() {
    return Row(
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => context.go('/users'),
            child: Text(
              _isAdminView ? 'Employees' : 'Users',
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: EmTokens.muted(context),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '/',
            style: AppShellTokens.inter(
              fontSize: 12.5,
              color: EmTokens.muted(context),
            ),
          ),
        ),
        Text(
          _isAdminView ? 'Team tree' : 'User tree',
          style: AppShellTokens.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: EmTokens.ink(context),
          ),
        ),
      ],
    );
  }

  Widget _buildPageHeader() {
    final narrow = MediaQuery.of(context).size.width < 860;
    final canAdd = RoleGuard.canAction('page.employees.add');

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _isAdminView ? 'Team tree' : 'User tree',
          style: AppShellTokens.inter(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: EmTokens.ink(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Who reports to whom, and who is active right now.',
          style: AppShellTokens.inter(
            fontSize: 13,
            color: EmTokens.muted(context),
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: narrow ? WrapAlignment.start : WrapAlignment.end,
      children: [
        EmSegmentedToggle(
          selectedKey: _view,
          options: const [
            EmSegmentOption(key: 'tree', label: 'Tree'),
            EmSegmentOption(key: 'list', label: 'List'),
          ],
          onSelected: (next) => setState(() => _view = next),
        ),
        Tooltip(
          message: 'Refresh tree',
          child: Material(
            color: EmTokens.panelBg(context),
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              onTap: _loading ? null : _loadTree,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: EmTokens.line(context)),
                ),
                child: _loading
                    ? Padding(
                        padding: const EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: EmTokens.green,
                        ),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: EmTokens.ink(context),
                      ),
              ),
            ),
          ),
        ),
        if (canAdd)
          FilledButton.icon(
            onPressed: () => context.go('/users'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              backgroundColor: EmTokens.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: Text(
              'Add employee',
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );

    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title,
          const SizedBox(height: 12),
          actions,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: title),
        const SizedBox(width: 16),
        actions,
      ],
    );
  }

  Widget _buildKpiStrip() {
    final total = _allUsers.length;
    final activeCount = _allUsers.where((u) => u.isActive).length;
    final offCount = total - activeCount;
    final salesCount =
        _allUsers.where((u) => u.roleName.toLowerCase() == 'sales').length;
    final teleCount = _allUsers
        .where((u) => u.roleName.toLowerCase() == 'telecaller')
        .length;

    final cards = [
      EmKpiCard(
        label: 'Total people',
        value: '$total',
        hint: 'Full reporting line',
        dot: EmTokens.greenBright,
      ),
      EmKpiCard(
        label: 'Can log in',
        value: '$activeCount',
        hint: '$offCount paused / login off',
        dot: EmTokens.green,
      ),
      EmKpiCard(
        label: 'Salespeople',
        value: '$salesCount',
        hint: 'Close deals & site visits',
        dot: const Color(0xFF3B82F6),
      ),
      EmKpiCard(
        label: 'Telecallers',
        value: '$teleCount',
        hint: 'First call & qualify leads',
        dot: EmTokens.violet,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 880 ? 4 : 2;
        const gap = 12.0;
        final cardW = (w - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: List.generate(cards.length, (i) {
            return SizedBox(width: cardW, child: cards[i]);
          }),
        );
      },
    );
  }

  Widget _buildMainCard() {
    final dark = EmTokens.isDark(context);
    final adminsCount = _isAdminView
        ? 0
        : _allUsers.where((u) => _isAdminRole(u.roleName)).length;
    final teleCount = _allUsers
        .where((u) => _isTelecallerRole(u.roleName))
        .length;
    final salesCount =
        _allUsers.where((u) => _isSalesRole(u.roleName)).length;
    final otherCount = _allUsers.length - adminsCount - teleCount - salesCount;

    final parts = <String>[
      if (adminsCount > 0)
        '$adminsCount administrator${adminsCount == 1 ? '' : 's'}',
      if (teleCount > 0)
        '$teleCount telecaller${teleCount == 1 ? '' : 's'}',
      if (salesCount > 0)
        '$salesCount salesperson${salesCount == 1 ? '' : 's'}',
      if (otherCount > 0) '$otherCount other',
    ];
    final summaryText = parts.isEmpty
        ? 'No team members loaded yet'
        : parts.join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: EmTokens.panelBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EmTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // .xch card header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: EmTokens.line(context)),
              ),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isAdminView
                          ? _orgTitle
                          : (_superAdmin?.fullName ?? 'Platform Hierarchy'),
                      style: AppShellTokens.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: EmTokens.ink(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      summaryText,
                      style: AppShellTokens.inter(
                        fontSize: 12.5,
                        color: EmTokens.muted(context),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _LegendItem(
                      dotColor: EmTokens.greenBright,
                      label: 'Can log in',
                    ),
                    _LegendItem(
                      dotColor: dark
                          ? const Color(0xFF64748B)
                          : const Color(0xFF9CA3AF),
                      label: 'Login off',
                    ),
                  ],
                ),
              ],
            ),
          ),

          // .xf filter/search bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: EmTokens.line(context)),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 600;
                final searchBox = SizedBox(
                  height: 36,
                  width: wide ? 280 : constraints.maxWidth,
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      color: EmTokens.ink(context),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search name, role, email or phone...',
                      hintStyle: AppShellTokens.inter(
                        fontSize: 12.5,
                        color: EmTokens.muted(context),
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 16,
                        color: EmTokens.muted(context),
                      ),
                      suffixIcon: _searching
                          ? Padding(
                              padding: const EdgeInsets.all(10),
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: EmTokens.green,
                                ),
                              ),
                            )
                          : (_searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: EmTokens.muted(context),
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                )
                              : null),
                      isDense: true,
                      filled: true,
                      fillColor: dark
                          ? EmTokens.pageBg(context)
                          : const Color(0xFFF9FAFB),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: EmTokens.line(context)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: EmTokens.line(context)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: EmTokens.greenBright),
                      ),
                    ),
                  ),
                );

                final zoomControls = _view == 'tree'
                    ? _ZoomPillBar(
                        scale: _scale,
                        onZoomOut: () => _zoomBy(-0.12),
                        onReset: _resetZoom,
                        onZoomIn: () => _zoomBy(0.12),
                      )
                    : Text(
                        '${_visibleUsers.length} ${_visibleUsers.length == 1 ? 'person' : 'people'}',
                        style: AppShellTokens.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: EmTokens.muted(context),
                        ),
                      );

                if (wide) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      searchBox,
                      zoomControls,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchBox,
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: zoomControls,
                    ),
                  ],
                );
              },
            ),
          ),

          // Body
          _buildCardBody(),
        ],
      ),
    );
  }

  Widget _buildCardBody() {
    if (_loading && _allUsers.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null && _allUsers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: EmTokens.red,
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: AppShellTokens.inter(
                fontSize: 13.5,
                color: EmTokens.ink(context),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _loadTree,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_visibleUsers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_tree_outlined,
              size: 40,
              color: EmTokens.muted(context),
            ),
            const SizedBox(height: 10),
            Text(
              _searchQuery.isNotEmpty
                  ? 'No team members match "$_searchQuery"'
                  : 'No users found in hierarchy',
              textAlign: TextAlign.center,
              style: AppShellTokens.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: EmTokens.ink(context),
              ),
            ),
            if (_searchQuery.isNotEmpty) ...[
              const SizedBox(height: 6),
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  _onSearchChanged('');
                },
                child: const Text('Clear search'),
              ),
            ],
          ],
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _view == 'list'
          ? _buildListView(key: const ValueKey('tree-list-view'))
          : _buildTreeCanvas(key: const ValueKey('tree-graph-view')),
    );
  }

  Widget _buildTreeCanvas({Key? key}) {
    final visibleIds = _visibleUsers.map((u) => u.id).toSet();

    Widget treeWidget;
    if (_isAdminView) {
      final list = _visibleUsers;
      final telecallers = list
          .where((u) => _isTelecallerRole(u.roleName))
          .toList()
        ..sort((a, b) => a.fullName.compareTo(b.fullName));
      final sales = list
          .where((u) => _isSalesRole(u.roleName))
          .toList()
        ..sort((a, b) => a.fullName.compareTo(b.fullName));
      final others = list
          .where((u) {
            return !_isAdminRole(u.roleName) &&
                !_isTelecallerRole(u.roleName) &&
                !_isSalesRole(u.roleName);
          })
          .toList()
        ..sort((a, b) => a.fullName.compareTo(b.fullName));

      final groups = <({String label, List<_TreeUser> users})>[
        if (telecallers.isNotEmpty || _searchQuery.isEmpty)
          (label: 'TELECALLERS · ${telecallers.length}', users: telecallers),
        if (sales.isNotEmpty || _searchQuery.isEmpty)
          (label: 'SALESPERSONS · ${sales.length}', users: sales),
        if (others.isNotEmpty)
          (label: 'OTHERS · ${others.length}', users: others),
      ];

      treeWidget = _AdminOrgTreeDiagram(
        orgTitle: _orgTitle,
        rootSubtitle:
            '$_adminRootLabel · ${list.length} ${list.length == 1 ? 'employee' : 'employees'}',
        groups: groups,
        onTapUser: (u) => context.go('/users/${u.id}'),
      );
    } else {
      final filteredBranches = <_AdminBranch>[];
      for (final b in _branches) {
        final adminMatches = visibleIds.contains(b.admin.id);
        final matchingSales =
            b.sales.where((s) => visibleIds.contains(s.id)).toList();
        final matchingTele =
            b.telecallers.where((t) => visibleIds.contains(t.id)).toList();
        final matchingOthers =
            b.others.where((o) => visibleIds.contains(o.id)).toList();
        if (adminMatches ||
            matchingSales.isNotEmpty ||
            matchingTele.isNotEmpty ||
            matchingOthers.isNotEmpty) {
          filteredBranches.add(
            _AdminBranch(
              admin: b.admin,
              sales: matchingSales,
              telecallers: matchingTele,
              others: matchingOthers,
            ),
          );
        }
      }
      final filteredUnlinked =
          _unlinkedUsers.where((u) => visibleIds.contains(u.id)).toList();

      treeWidget = _SuperAdminOrgTreeDiagram(
        superAdmin: _superAdmin,
        orgTitle: _orgTitle,
        totalPeople: _visibleUsers.length,
        branches: filteredBranches,
        unlinked: filteredUnlinked,
        onTapUser: (u) => context.go('/users/${u.id}'),
      );
    }

    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
      child: InteractiveViewer(
        transformationController: _transformController,
        panEnabled: _scale > 1.0,
        scaleEnabled: true,
        minScale: 0.65,
        maxScale: 1.5,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: (MediaQuery.of(context).size.width - 120).clamp(
                320.0,
                1600.0,
              ),
            ),
            child: Center(child: treeWidget),
          ),
        ),
      ),
    );
  }

  Widget _buildListView({Key? key}) {
    final list = _visibleUsers;
    final compact = MediaQuery.of(context).size.width < 680;
    final lineColor = EmTokens.line(context);

    if (compact) {
      return ListView.separated(
        key: key,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: list.length,
        separatorBuilder: (_, _) => Divider(height: 1, color: lineColor),
        itemBuilder: (context, index) {
          final u = list[index];
          return InkWell(
            onTap: () => context.go('/users/${u.id}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  _UserNodeAvatar(name: u.fullName, role: u.roleName, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          u.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppShellTokens.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: EmTokens.ink(context),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            EmRoleBadge(role: u.roleName),
                            _LoginStatusPill(isActive: u.isActive),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: EmTokens.muted(context),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Table Header (.xt th)
        Container(
          color: EmTokens.rowHoverBg(context),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text('PERSON', style: _thStyle(context)),
              ),
              Expanded(
                flex: 2,
                child: Text('ROLE', style: _thStyle(context)),
              ),
              Expanded(
                flex: 2,
                child: Text('REPORTS TO', style: _thStyle(context)),
              ),
              Expanded(
                flex: 2,
                child: Text('LOGIN', style: _thStyle(context)),
              ),
              const SizedBox(width: 24),
            ],
          ),
        ),
        Divider(height: 1, color: lineColor),
        ...List.generate(list.length, (i) {
          final u = list[i];
          return Column(
            children: [
              _ListRowTile(
                user: u,
                reportsTo: _reportsToLabel(u),
                onTap: () => context.go('/users/${u.id}'),
              ),
              if (i != list.length - 1) Divider(height: 1, color: lineColor),
            ],
          );
        }),
      ],
    );
  }

  TextStyle _thStyle(BuildContext context) {
    return AppShellTokens.inter(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      color: EmTokens.muted(context),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color dotColor;
  final String label;

  const _LegendItem({required this.dotColor, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppShellTokens.inter(
            fontSize: 12,
            color: EmTokens.muted(context),
          ),
        ),
      ],
    );
  }
}

class _ZoomPillBar extends StatelessWidget {
  final double scale;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;
  final VoidCallback onZoomIn;

  const _ZoomPillBar({
    required this.scale,
    required this.onZoomOut,
    required this.onReset,
    required this.onZoomIn,
  });

  @override
  Widget build(BuildContext context) {
    final pct = '${(scale * 100).round()}%';
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: EmTokens.soft(context),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: EmTokens.line(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _zoomBtn(context, Icons.remove_rounded, onZoomOut),
          InkWell(
            onTap: onReset,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                pct,
                style: AppShellTokens.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: EmTokens.ink(context),
                ),
              ),
            ),
          ),
          _zoomBtn(context, Icons.add_rounded, onZoomIn),
        ],
      ),
    );
  }

  Widget _zoomBtn(BuildContext context, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 28,
        height: 30,
        child: Icon(icon, size: 15, color: EmTokens.muted(context)),
      ),
    );
  }
}

class _RootOrgCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _RootOrgCard({
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    final card = Container(
      constraints: const BoxConstraints(minWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1E293B) : const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark ? const Color(0xFF334155) : const Color(0xFF111827),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppShellTokens.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: card),
    );
  }
}

class _AdminOrgTreeDiagram extends StatelessWidget {
  final String orgTitle;
  final String rootSubtitle;
  final List<({String label, List<_TreeUser> users})> groups;
  final ValueChanged<_TreeUser> onTapUser;

  const _AdminOrgTreeDiagram({
    required this.orgTitle,
    required this.rootSubtitle,
    required this.groups,
    required this.onTapUser,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = EmTokens.line(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RootOrgCard(
          title: orgTitle,
          subtitle: rootSubtitle,
        ),
        if (groups.isNotEmpty) ...[
          Container(width: 1.5, height: 22, color: lineColor),
          CustomPaint(
            painter: _FanConnectorPainter(
              count: groups.length,
              color: lineColor,
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: groups.asMap().entries.map((entry) {
                  final isLast = entry.key == groups.length - 1;
                  final g = entry.value;
                  return Padding(
                    padding: EdgeInsets.only(right: isLast ? 0 : 28),
                    child: _GroupColumn(
                      label: g.label,
                      users: g.users,
                      onTapUser: onTapUser,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SuperAdminOrgTreeDiagram extends StatelessWidget {
  final _TreeUser? superAdmin;
  final String orgTitle;
  final int totalPeople;
  final List<_AdminBranch> branches;
  final List<_TreeUser> unlinked;
  final ValueChanged<_TreeUser> onTapUser;

  const _SuperAdminOrgTreeDiagram({
    required this.superAdmin,
    required this.orgTitle,
    required this.totalPeople,
    required this.branches,
    required this.unlinked,
    required this.onTapUser,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = EmTokens.line(context);
    final childCount = branches.length + (unlinked.isNotEmpty ? 1 : 0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RootOrgCard(
          title: superAdmin?.fullName ?? orgTitle,
          subtitle:
              '${superAdmin != null ? 'Super Admin' : 'Platform Root'} · $totalPeople ${totalPeople == 1 ? 'person' : 'people'}',
          onTap: superAdmin == null ? null : () => onTapUser(superAdmin!),
        ),
        if (childCount > 0) ...[
          Container(width: 1.5, height: 22, color: lineColor),
          CustomPaint(
            painter: _FanConnectorPainter(
              count: childCount,
              color: lineColor,
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...branches.asMap().entries.map((entry) {
                    final b = entry.value;
                    final hasMore =
                        entry.key < branches.length - 1 || unlinked.isNotEmpty;
                    final subGroups = <({String label, List<_TreeUser> users})>[
                      if (b.telecallers.isNotEmpty)
                        (
                          label: 'TELECALLERS · ${b.telecallers.length}',
                          users: b.telecallers,
                        ),
                      if (b.sales.isNotEmpty)
                        (
                          label: 'SALESPERSONS · ${b.sales.length}',
                          users: b.sales,
                        ),
                      if (b.others.isNotEmpty)
                        (
                          label: 'OTHERS · ${b.others.length}',
                          users: b.others,
                        ),
                    ];

                    return Padding(
                      padding: EdgeInsets.only(right: hasMore ? 28 : 0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _EmployeeNodeCard(
                            user: b.admin,
                            subtitle: b.admin.email.isNotEmpty
                                ? b.admin.email
                                : b.admin.roleName,
                            onTap: () => onTapUser(b.admin),
                          ),
                          if (subGroups.isNotEmpty) ...[
                            Container(width: 1.5, height: 20, color: lineColor),
                            CustomPaint(
                              painter: _FanConnectorPainter(
                                count: subGroups.length,
                                color: lineColor,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 16),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: subGroups.asMap().entries.map((se) {
                                    final isSubLast =
                                        se.key == subGroups.length - 1;
                                    return Padding(
                                      padding: EdgeInsets.only(
                                        right: isSubLast ? 0 : 18,
                                      ),
                                      child: _GroupColumn(
                                        label: se.value.label,
                                        users: se.value.users,
                                        onTapUser: onTapUser,
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                  if (unlinked.isNotEmpty)
                    _GroupColumn(
                      label: 'UNLINKED · ${unlinked.length}',
                      users: unlinked,
                      onTapUser: onTapUser,
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GroupColumn extends StatelessWidget {
  final String label;
  final List<_TreeUser> users;
  final ValueChanged<_TreeUser> onTapUser;

  const _GroupColumn({
    required this.label,
    required this.users,
    required this.onTapUser,
  });

  @override
  Widget build(BuildContext context) {
    final lineColor = EmTokens.line(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: EmTokens.soft(context),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: lineColor),
          ),
          child: Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: EmTokens.muted(context),
            ),
          ),
        ),
        if (users.isEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: 230,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: EmTokens.rowHoverBg(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: lineColor),
            ),
            child: Text(
              'No members in this group',
              textAlign: TextAlign.center,
              style: AppShellTokens.inter(
                fontSize: 12,
                color: EmTokens.muted(context),
              ),
            ),
          ),
        ] else
          ...users.map((u) {
            final sub = u.email.isNotEmpty
                ? u.email
                : (u.mobile?.isNotEmpty == true ? u.mobile! : u.roleName);
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _EmployeeNodeCard(
                user: u,
                subtitle: sub,
                onTap: () => onTapUser(u),
              ),
            );
          }),
      ],
    );
  }
}

class _EmployeeNodeCard extends StatefulWidget {
  final _TreeUser user;
  final String subtitle;
  final VoidCallback onTap;

  const _EmployeeNodeCard({
    required this.user,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_EmployeeNodeCard> createState() => _EmployeeNodeCardState();
}

class _EmployeeNodeCardState extends State<_EmployeeNodeCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    final active = widget.user.isActive;
    final lineColor = EmTokens.line(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Opacity(
          opacity: active ? 1.0 : 0.62,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
            width: 230,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: EmTokens.panelBg(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _hovered ? EmTokens.greenBright : lineColor,
              ),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: EmTokens.greenBright.withValues(
                          alpha: dark ? 0.14 : 0.12,
                        ),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Row(
                    children: [
                      _UserNodeAvatar(
                        name: widget.user.fullName,
                        role: widget.user.roleName,
                        size: 34,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.user.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: EmTokens.ink(context),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              widget.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 11,
                                color: EmTokens.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: Tooltip(
                    message: active ? 'Can log in' : 'Login off',
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active
                            ? EmTokens.greenBright
                            : (dark
                                ? const Color(0xFF475569)
                                : const Color(0xFFD1D5DB)),
                      ),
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

class _UserNodeAvatar extends StatelessWidget {
  final String name;
  final String role;
  final double size;

  const _UserNodeAvatar({
    required this.name,
    required this.role,
    required this.size,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    final bg = EmTokens.roleBg(role, dark: dark);
    final fg = EmTokens.roleColor(role, dark: dark);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      child: Text(
        _initials,
        style: AppShellTokens.inter(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _ListRowTile extends StatefulWidget {
  final _TreeUser user;
  final String reportsTo;
  final VoidCallback onTap;

  const _ListRowTile({
    required this.user,
    required this.reportsTo,
    required this.onTap,
  });

  @override
  State<_ListRowTile> createState() => _ListRowTileState();
}

class _ListRowTileState extends State<_ListRowTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    final subLine = u.email.isNotEmpty
        ? u.email
        : (u.mobile?.isNotEmpty == true ? u.mobile! : '—');
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          color: _hovered ? EmTokens.rowHoverBg(context) : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    _UserNodeAvatar(
                      name: u.fullName,
                      role: u.roleName,
                      size: 32,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            u.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: EmTokens.ink(context),
                            ),
                          ),
                          Text(
                            subLine,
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
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: EmRoleBadge(role: u.roleName),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  widget.reportsTo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 12.5,
                    color: EmTokens.muted(context),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _LoginStatusPill(isActive: u.isActive),
                ),
              ),
              SizedBox(
                width: 24,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: _hovered
                      ? EmTokens.ink(context)
                      : EmTokens.muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginStatusPill extends StatelessWidget {
  final bool isActive;

  const _LoginStatusPill({required this.isActive});

  @override
  Widget build(BuildContext context) {
    final dark = EmTokens.isDark(context);
    final bg = isActive
        ? (dark ? const Color(0x1E10B981) : EmTokens.greenSoft)
        : (dark ? const Color(0xFF1F2937) : const Color(0xFFF3F4F6));
    final fg = isActive
        ? (dark ? AppShellTokens.emeraldLightText : const Color(0xFF047857))
        : EmTokens.muted(context);
    final dot = isActive
        ? EmTokens.greenBright
        : (dark ? const Color(0xFF64748B) : const Color(0xFF9CA3AF));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            isActive ? 'Can log in' : 'Login off',
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _FanConnectorPainter extends CustomPainter {
  final int count;
  final Color color;

  const _FanConnectorPainter({
    required this.count,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (count <= 0) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    if (count == 1) {
      final cx = size.width / 2;
      canvas.drawLine(Offset(cx, 0), Offset(cx, 18), paint);
      return;
    }

    final step = size.width / count;
    final firstCenter = step / 2;
    final lastCenter = size.width - step / 2;
    canvas.drawLine(Offset(firstCenter, 0), Offset(lastCenter, 0), paint);

    for (int i = 0; i < count; i++) {
      final cx = step * i + step / 2;
      canvas.drawLine(Offset(cx, 0), Offset(cx, 18), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FanConnectorPainter oldDelegate) {
    return oldDelegate.count != count || oldDelegate.color != color;
  }
}

class _TreeUser {
  final String id;
  final String fullName;
  final String email;
  final String? mobile;
  final String roleName;
  final bool isActive;
  final String? parentUserId;

  const _TreeUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.mobile,
    required this.roleName,
    required this.isActive,
    required this.parentUserId,
  });

  factory _TreeUser.fromJson(Map<String, dynamic> json) {
    String roleName = 'Unknown';
    final rolesObj = json['roles'];
    final roleObj = json['role'];
    if (rolesObj is Map) {
      roleName = rolesObj['name']?.toString() ?? 'Unknown';
    } else if (roleObj is Map) {
      roleName = roleObj['name']?.toString() ?? 'Unknown';
    } else {
      final raw = json['roleName'] ?? json['role_name'] ?? json['role'];
      if (raw != null && raw.toString().trim().isNotEmpty) {
        roleName = raw.toString();
      }
    }

    final parentRaw =
        json['parent_user_id'] ?? json['admin_id'] ?? json['adminId'];

    return _TreeUser(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Unknown').toString(),
      email: (json['email'] ?? '').toString(),
      mobile: json['mobile']?.toString(),
      roleName: roleName,
      isActive: json['is_active'] ?? true,
      parentUserId: parentRaw?.toString(),
    );
  }
}

class _AdminBranch {
  final _TreeUser admin;
  final List<_TreeUser> sales;
  final List<_TreeUser> telecallers;
  final List<_TreeUser> others;

  const _AdminBranch({
    required this.admin,
    required this.sales,
    required this.telecallers,
    required this.others,
  });
}
