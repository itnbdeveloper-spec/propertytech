import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../bloc/users_bloc.dart';
import '../models/user_model.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/models/user_model.dart' as auth_model;
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/design_system/widgets/cards.dart';
import '../../../core/design_system/widgets/buttons.dart';
import '../../../core/design_system/widgets/inputs.dart';
import '../../../core/design_system/widgets/crm_network_image.dart';
import '../../../core/design_system/widgets/app_status_snackbar.dart';
import '../../../core/api/api_constants.dart';
import '../../../core/api/dio_client.dart';
import '../../../core/search/search_request_gate.dart';
import '../../../core/api/cloudinary_uploader.dart';
import '../../properties/models/property_model.dart';
import '../../properties/repository/properties_repository.dart';
import '../../properties/services/properties_service.dart';
import '../../requirements/models/requirement_model.dart';
import '../../requirements/repository/requirements_repository.dart';
import '../../requirements/services/requirements_service.dart';
import '../utils/employee_activity.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http_parser/http_parser.dart';
import 'package:go_router/go_router.dart';
import '../../../core/security/permission_matrix_service.dart';
import '../../../core/security/role_guard.dart';
import '../widgets/employees_ui/employees_tokens.dart';
import '../widgets/employees_ui/employees_widgets.dart';

class UsersScreen extends StatefulWidget {
  final int initialTabIndex;

  const UsersScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  final SearchRequestGate _searchGate = SearchRequestGate();
  String? _selectedRoleId;
  String _selectedStatus = "All";

  List<dynamic> _passwordResets = [];
  bool _isLoadingResets = false;
  int _activeTabIndex = 0;
  bool _isUploadingPhoto = false;

  /// New_UI filter chips (employees.html). Role uses name match; login maps to status.
  String _roleChip = ''; // '' | Sales | Telecaller
  String _loginChip = ''; // '' | 1 | 0
  String? _focusedUserId;

  List<PropertyModel> _properties = const [];
  List<RequirementModel> _requirements = const [];
  List<Map<String, dynamic>> _followupRows = const [];
  Map<String, Map<String, dynamic>> _monitorByUserId = const {};
  bool _loadingWorkload = false;

  @override
  void initState() {
    super.initState();
    _activeTabIndex = widget.initialTabIndex;
    _triggerFetch();
    _fetchPasswordResets();
    _loadWorkloadMetrics();
    _employeeActionSignature = _currentEmployeeActionSignature();
    PermissionMatrixService.instance.addListener(_onEmployeeActionPermissionsChanged);
  }

  @override
  void didUpdateWidget(covariant UsersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex &&
        widget.initialTabIndex != _activeTabIndex) {
      setState(() {
        _activeTabIndex = widget.initialTabIndex;
      });
    }
  }

  @override
  void dispose() {
    PermissionMatrixService.instance.removeListener(_onEmployeeActionPermissionsChanged);
    _searchGate.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String _employeeActionSignature = '';

  bool _can(String actionKey) => RoleGuard.canAction(actionKey);

  String _currentEmployeeActionSignature() => PermissionMatrixService.adminActionKeys
      .where((k) => k.startsWith('page.employees.'))
      .map((k) => _can(k) ? '1' : '0')
      .join();

  void _onEmployeeActionPermissionsChanged() {
    final signature = _currentEmployeeActionSignature();
    if (!mounted || signature == _employeeActionSignature) return;
    _employeeActionSignature = signature;
    setState(() {});
  }

  Future<void> _loadWorkloadMetrics() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! Authenticated) return;
    if (!mounted) return;
    setState(() => _loadingWorkload = true);

    List<PropertyModel> props = const [];
    List<RequirementModel> reqs = const [];
    List<Map<String, dynamic>> followups = const [];
    final Map<String, Map<String, dynamic>> monitorMap = {};

    try {
      final resp = await PropertiesService().getProperties(
        includeDeleted: false,
      );
      final data = resp['data'] as Map<String, dynamic>? ?? const {};
      final list = data['properties'] as List? ?? const [];
      props = list
          .whereType<Map>()
          .map((e) => PropertyModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      try {
        props = await PropertiesRepository().getProperties(
          refreshFromServer: true,
          includeDeleted: false,
        );
      } catch (_) {}
    }

    try {
      final resp = await RequirementsService().getRequirements();
      final data = resp['data'] as Map<String, dynamic>? ?? const {};
      final list = data['requirements'] as List? ?? const [];
      reqs = list
          .whereType<Map>()
          .map((e) => RequirementModel.fromJson(Map<String, dynamic>.from(e)))
          .where((r) => r.status.trim().toLowerCase() != 'bin')
          .toList();
    } catch (_) {
      try {
        final local = await RequirementsRepository().getRequirements(
          refreshFromServer: true,
        );
        reqs = local
            .where((r) => r.status.trim().toLowerCase() != 'bin')
            .toList();
      } catch (_) {}
    }

    try {
      final res = await DioClient.dio.get('/followups');
      final body = res.data;
      if (body is Map && body['data'] is Map) {
        final list = body['data']['followups'] as List? ?? const [];
        followups = list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}

    try {
      final res = await DioClient.dio.get(ApiConstants.adminAllocationMonitor);
      final body = res.data;
      final data = body is Map ? body['data'] : null;
      if (data is Map) {
        for (final key in ['telecallers', 'salesTeam']) {
          final rows = data[key];
          if (rows is List) {
            for (final item in rows.whereType<Map>()) {
              final m = Map<String, dynamic>.from(item);
              final uid = (m['id'] ?? m['userId'] ?? '').toString().trim();
              if (uid.isNotEmpty) {
                monitorMap[uid] = m;
              }
            }
          }
        }
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _properties = props;
      _requirements = reqs;
      _followupRows = followups;
      _monitorByUserId = monitorMap;
      _loadingWorkload = false;
    });
  }

  EmWorkloadStats _workloadFor(UserModel user) {
    final mon = _monitorByUserId[user.id];
    int monInt(List<String> keys) {
      if (mon == null) return 0;
      for (final k in keys) {
        final v = mon[k];
        if (v is num) return v.toInt();
        final p = int.tryParse(v?.toString() ?? '');
        if (p != null) return p;
      }
      return 0;
    }

    final role = user.roleName.trim().toLowerCase();
    final isSales = role == 'sales';
    final propsAdded = _properties
        .where(
          (p) => isSales
              ? EmployeeActivity.isPropertyAddedBy(p, user)
              : EmployeeActivity.belongsToProperty(p, user),
        )
        .length;

    bool isFollowupStatus(String statusStr) {
      final s = statusStr.trim().toLowerCase();
      return s == 'follow-up' ||
          s == 'followup' ||
          s == 're-followup' ||
          s == 'refollowup' ||
          s == 'pending';
    }

    int countOpenFollowups(List<RequirementModel> list) {
      if (_followupRows.isNotEmpty) {
        final fromRows = _followupRows.where((row) {
          final status = (row['status'] ?? '').toString();
          if (!EmployeeActivity.isOpenFollowupStatus(status)) return false;
          final actorId =
              (row['created_by'] ?? row['createdBy'] ?? '').toString();
          final creator = row['creator'];
          final actorName = creator is Map
              ? (creator['full_name'] ?? creator['fullName'])?.toString()
              : (row['creator_name'] ?? row['creatorName'])?.toString();
          return EmployeeActivity.matchesActor(
            user,
            id: actorId,
            name: actorName,
          );
        }).length;
        if (fromRows > 0) return fromRows;
      }
      return list.where((r) {
        if (EmployeeActivity.isWon(r) || EmployeeActivity.isRejected(r)) {
          return false;
        }
        return isFollowupStatus(r.status) ||
            EmployeeActivity.followupAt(r) != null;
      }).length;
    }

    if (role == 'telecaller') {
      final created = _requirements
          .where((r) => EmployeeActivity.isCreatedBy(r, user))
          .toList();
      final passedFromReqs = created
          .where(
            (r) =>
                (r.assignedTo ?? '').trim().isNotEmpty &&
                r.assignedTo != user.id,
          )
          .length;

      final calls = monInt([
        'totalCalls',
        'callsThisMonth',
        'totalAssigned',
        'allocatedLeads',
        'currentWorkload',
      ]);
      final interested = monInt(['interested', 'callbacks', 'salesTransfers']);
      final passed = monInt(['salesTransfers', 'passedToSales']);
      final monCallbacks = monInt(['callbacks']);
      final fuCount = countOpenFollowups(created);

      return EmWorkloadStats(
        primary: calls > created.length ? calls : created.length,
        secondary: interested > 0 ? interested : passedFromReqs,
        addedLeads: created.length,
        propertiesAdded: propsAdded,
        tertiary: fuCount > monCallbacks ? fuCount : monCallbacks,
        quaternary: passed > 0 ? passed : passedFromReqs,
      );
    }

    final owned = _requirements
        .where(
          (r) => isSales
              ? EmployeeActivity.isSalesOwnedLead(r, user)
              : EmployeeActivity.belongsToRequirement(r, user),
        )
        .toList();
    final addedLeads = _requirements
        .where((r) => EmployeeActivity.isCreatedBy(r, user))
        .length;
    final won = owned.where(EmployeeActivity.isWon).length;
    final activeReqs = owned
        .where((r) => !EmployeeActivity.isWon(r) && !EmployeeActivity.isRejected(r))
        .length;
    final followupsDue = countOpenFollowups(owned);

    final monTotal = monInt(['totalAssigned', 'allocatedLeads', 'currentWorkload']);
    final monAlloc = monInt(['currentWorkload', 'allocatedLeads', 'totalAssigned']);

    return EmWorkloadStats(
      primary: owned.length > monTotal ? owned.length : monTotal,
      secondary: activeReqs > monAlloc ? activeReqs : monAlloc,
      addedLeads: addedLeads,
      propertiesAdded: propsAdded,
      tertiary: followupsDue,
      quaternary: won,
    );
  }

  Future<void> _fetchPasswordResets() async {
    final authState = context.read<AuthBloc>().state;
    // Only fetch if authenticated and caller is Admin or Super Admin
    if (authState is Authenticated) {
      final roleName = authState.user.role;
      if (roleName != 'Admin' && roleName != 'Super Admin') {
        return;
      }
    } else {
      return;
    }

    if (!mounted) return;
    setState(() {
      _isLoadingResets = true;
    });
    try {
      final response = await DioClient.dio.get('/users/password-resets');
      final data = response.data['data']['resets'] as List? ?? [];
      if (!mounted) return;
      setState(() {
        _passwordResets = data;
        _isLoadingResets = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingResets = false;
      });
    }
  }

  void _triggerFetch() {
    context.read<UsersBloc>().add(
      FetchUsers(
        search: _searchController.text.trim(),
        roleId: _selectedRoleId,
        status: _selectedStatus,
      ),
    );
  }

  void _showAddEditUserDialog([UserModel? user, String? initialRoleName]) {
    final isEditing = user != null;
    final formKey = GlobalKey<FormState>();

    final nameController = TextEditingController(text: user?.fullName);
    final emailController = TextEditingController(text: user?.email);
    final mobileController = TextEditingController(text: user?.mobile);
    final passwordController = TextEditingController();

    String? localSelectedRoleId = user?.roleId;
    bool obscurePassword = true;
    String? uploadedPhotoUrl = user?.profilePhoto;

    showDialog(
      context: context,
      builder: (dialogContext) {
        final authState = context.read<AuthBloc>().state;
        final callerRole = authState is Authenticated
            ? authState.user.role
            : '';

        final usersState = context.read<UsersBloc>().state;
        List<RoleModel> roles = [];
        if (usersState is UsersLoaded) {
          if (callerRole == 'Admin' || callerRole == 'Telecaller') {
            final salesRole = usersState.roles.firstWhere(
              (r) => r.name.toLowerCase() == 'sales',
              orElse: () => const RoleModel(id: '', name: 'Sales', description: ''),
            );
            final telecallerRole = usersState.roles.firstWhere(
              (r) => r.name.toLowerCase() == 'telecaller',
              orElse: () => const RoleModel(id: '', name: 'Telecaller', description: ''),
            );
            roles = [
              if (salesRole.id.isNotEmpty) salesRole,
              if (telecallerRole.id.isNotEmpty) telecallerRole,
            ];
          } else if (callerRole == 'Super Admin') {
            roles = usersState.roles
                .where((r) => r.name.toLowerCase() != 'super admin')
                .toList();
          }
        }

        if (localSelectedRoleId == null && roles.isNotEmpty) {
          if (initialRoleName != null) {
            final match = roles.where(
              (r) => r.name.toLowerCase() == initialRoleName.toLowerCase(),
            );
            if (match.isNotEmpty) {
              localSelectedRoleId = match.first.id;
            }
          }
          localSelectedRoleId ??= roles.any((r) => r.id == user?.roleId)
              ? user?.roleId
              : roles.first.id;
        }

        return StatefulBuilder(
          builder: (context, setState) {
            final isDark = EmTokens.isDark(context);
            final double screenWidth = MediaQuery.of(context).size.width;
            final bool isMobile = screenWidth < 600;

            InputDecoration fieldDecoration({
              String? hintText,
              Widget? suffixIcon,
            }) {
              return InputDecoration(
                isDense: true,
                filled: true,
                fillColor: AppShellTokens.surface(isDark),
                hintText: hintText,
                hintStyle: AppShellTokens.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: EmTokens.muted(context),
                ),
                suffixIcon: suffixIcon,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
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
                  borderSide: const BorderSide(
                    color: EmTokens.greenBright,
                    width: 1.4,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: const BorderSide(color: EmTokens.red),
                ),
              );
            }

            Widget labeledField({
              required String label,
              required Widget child,
            }) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: AppShellTokens.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: EmTokens.ink2(context),
                    ),
                  ),
                  const SizedBox(height: 5),
                  child,
                ],
              );
            }

            Widget buildTwoColRow(Widget left, Widget right) {
              if (isMobile) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    left,
                    const SizedBox(height: 12),
                    right,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: 12),
                  Expanded(child: right),
                ],
              );
            }

            return Dialog(
              backgroundColor: AppShellTokens.surface(isDark),
              elevation: 16,
              shadowColor: Colors.black.withValues(alpha: 0.35),
              insetPadding: isMobile
                  ? const EdgeInsets.symmetric(horizontal: 14, vertical: 20)
                  : const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: EmTokens.line(context)),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isMobile ? double.infinity : 540,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Modal Header (.pkf-dh)
                    Container(
                      padding: const EdgeInsets.fromLTRB(22, 20, 18, 14),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: EmTokens.line(context)),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppShellTokens.emeraldBgDark
                                  : AppShellTokens.emeraldBg,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              isEditing
                                  ? Icons.edit_outlined
                                  : Icons.person_outline_rounded,
                              size: 20,
                              color: isDark
                                  ? AppShellTokens.emeraldLightText
                                  : EmTokens.green,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEditing
                                      ? 'Edit details · ${user.fullName}'
                                      : 'Add employee',
                                  style: AppShellTokens.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: EmTokens.ink(context),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isEditing
                                      ? 'Modify their profile, role, and login credentials.'
                                      : 'They get a login and start receiving work based on Lead Allocation rules.',
                                  style: AppShellTokens.inter(
                                    fontSize: 12.5,
                                    height: 1.45,
                                    color: EmTokens.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => Navigator.pop(dialogContext),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: EmTokens.line(context)),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: EmTokens.muted(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Scrollable Form Body (.pkf-db)
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                        child: Form(
                          key: formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Employee Profile Photo Add Option
                              Center(
                                child: Column(
                                  children: [
                                    Stack(
                                      children: [
                                        Container(
                                          width: 82,
                                          height: 82,
                                          decoration: BoxDecoration(
                                            color: EmTokens.headerRowBg(context),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: EmTokens.line(context),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: ClipOval(
                                            child: _isUploadingPhoto
                                                ? const Center(
                                                    child: SizedBox(
                                                      width: 22,
                                                      height: 22,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2.2,
                                                        color: EmTokens.green,
                                                      ),
                                                    ),
                                                  )
                                                : (uploadedPhotoUrl != null &&
                                                        uploadedPhotoUrl!.isNotEmpty)
                                                    ? CrmNetworkImage(
                                                        url: uploadedPhotoUrl!,
                                                        fit: BoxFit.cover,
                                                        width: 82,
                                                        height: 82,
                                                        cacheLogicalWidth: 82,
                                                        error: (context) => Icon(
                                                          Icons.person_rounded,
                                                          size: 42,
                                                          color: EmTokens.muted(context),
                                                        ),
                                                      )
                                                    : Icon(
                                                        Icons.person_rounded,
                                                        size: 42,
                                                        color: EmTokens.muted(context),
                                                      ),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: 0,
                                          right: 0,
                                          child: MouseRegion(
                                            cursor: SystemMouseCursors.click,
                                            child: GestureDetector(
                                              onTap: _isUploadingPhoto
                                                  ? null
                                                  : () => _pickAndUploadPhoto(
                                                        setState,
                                                        (url) {
                                                          setState(() {
                                                            uploadedPhotoUrl = url;
                                                          });
                                                        },
                                                      ),
                                              child: Container(
                                                padding: const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  color: EmTokens.green,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: AppShellTokens.surface(isDark),
                                                    width: 2,
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.camera_alt_rounded,
                                                  size: 13,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Employee profile photo',
                                      style: AppShellTokens.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: EmTokens.muted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Row 1: Full name * | Role *
                              buildTwoColRow(
                                labeledField(
                                  label: 'Full name *',
                                  child: TextFormField(
                                    controller: nameController,
                                    style: AppShellTokens.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: EmTokens.ink(context),
                                    ),
                                    decoration: fieldDecoration(
                                      hintText: 'Enter complete name',
                                    ),
                                    validator: (val) =>
                                        val == null || val.trim().isEmpty
                                            ? 'Full name required'
                                            : null,
                                  ),
                                ),
                                labeledField(
                                  label: 'Role *',
                                  child: roles.isEmpty
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: EmTokens.redBg,
                                            borderRadius: BorderRadius.circular(9),
                                            border: Border.all(
                                              color: EmTokens.red.withValues(alpha: 0.4),
                                            ),
                                          ),
                                          child: Text(
                                            'No roles loaded',
                                            style: AppShellTokens.inter(
                                              fontSize: 12.5,
                                              color: EmTokens.redText,
                                            ),
                                          ),
                                        )
                                      : EmSelectDropdown<String>(
                                          value: localSelectedRoleId,
                                          hintText: 'Select role',
                                          options: roles
                                              .map(
                                                (r) => EmSelectOption<String>(
                                                  value: r.id,
                                                  label: r.name,
                                                ),
                                              )
                                              .toList(),
                                          validator: (val) {
                                            if (val == null || val.isEmpty) {
                                              return 'System role is required';
                                            }
                                            return null;
                                          },
                                          onChanged: (val) {
                                            setState(() {
                                              localSelectedRoleId = val;
                                            });
                                          },
                                        ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Row 2: Email (login ID) * | Mobile *
                              buildTwoColRow(
                                labeledField(
                                  label: 'Email (login ID) *',
                                  child: TextFormField(
                                    controller: emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    style: AppShellTokens.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: EmTokens.ink(context),
                                    ),
                                    decoration: fieldDecoration(
                                      hintText: 'user@nbrealty.com',
                                    ),
                                    validator: (val) =>
                                        val == null || val.trim().isEmpty
                                            ? 'Email required'
                                            : null,
                                  ),
                                ),
                                labeledField(
                                  label: 'Mobile *',
                                  child: TextFormField(
                                    controller: mobileController,
                                    keyboardType: TextInputType.phone,
                                    style: AppShellTokens.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: EmTokens.ink(context),
                                    ),
                                    decoration: fieldDecoration(
                                      hintText: 'e.g. 9876543210',
                                    ),
                                    validator: (val) {
                                      final digits = (val ?? '').replaceAll(
                                        RegExp(r'\D'),
                                        '',
                                      );
                                      if (digits.isEmpty) {
                                        return 'Phone number required';
                                      }
                                      if (digits.length != 10) {
                                        return 'Enter a valid 10-digit mobile';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Row 3: Password * (renamed from Temporary password; Works on / Max leads / Login access removed)
                              labeledField(
                                label: isEditing
                                    ? 'New Password (Optional)'
                                    : 'Password *',
                                child: TextFormField(
                                  controller: passwordController,
                                  obscureText: obscurePassword,
                                  style: AppShellTokens.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: EmTokens.ink(context),
                                  ),
                                  decoration: fieldDecoration(
                                    hintText: 'Min 8 characters',
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        obscurePassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        color: EmTokens.muted(context),
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          obscurePassword = !obscurePassword;
                                        });
                                      },
                                    ),
                                  ),
                                  validator: (val) {
                                    if (!isEditing && (val == null || val.isEmpty)) {
                                      return 'Password required';
                                    }
                                    if (val != null &&
                                        val.isNotEmpty &&
                                        val.length < 6) {
                                      return 'Password must be at least 6 characters';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Modal Footer (.pkf-df)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: EmTokens.headerRowBg(context),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(16),
                        ),
                        border: Border(
                          top: BorderSide(color: EmTokens.line(context)),
                        ),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              backgroundColor: AppShellTokens.surface(isDark),
                              side: BorderSide(color: EmTokens.line(context)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                            child: Text(
                              'Cancel',
                              style: AppShellTokens.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: EmTokens.ink(context),
                              ),
                            ),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: EmTokens.green,
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            onPressed: roles.isEmpty
                                ? null
                                : () {
                                    if (formKey.currentState?.validate() ?? false) {
                                      final String inputMobile =
                                          mobileController.text.trim();
                                      final String cleanInputMobile =
                                          inputMobile.replaceAll(
                                            RegExp(r'\D'),
                                            '',
                                          );

                                      if (!isEditing) {
                                        final usersState =
                                            context.read<UsersBloc>().state;
                                        if (usersState is UsersLoaded) {
                                          final exists = usersState.users.any((u) {
                                            final cleanUserMobile =
                                                (u.mobile ?? '').replaceAll(
                                                  RegExp(r'\D'),
                                                  '',
                                                );
                                            return cleanUserMobile ==
                                                cleanInputMobile;
                                          });
                                          if (exists) {
                                            showEmToast(
                                              context,
                                              'A user with this mobile number already exists.',
                                              isError: true,
                                            );
                                            return;
                                          }

                                          final emailExists = usersState.users.any(
                                            (u) =>
                                                u.email.trim().toLowerCase() ==
                                                emailController.text
                                                    .trim()
                                                    .toLowerCase(),
                                          );
                                          if (emailExists) {
                                            showEmToast(
                                              context,
                                              'A user with this email address already exists.',
                                              isError: true,
                                            );
                                            return;
                                          }
                                        }
                                      }

                                      final userData = {
                                        'full_name': nameController.text.trim(),
                                        'email': emailController.text.trim(),
                                        'mobile': inputMobile,
                                        'role_id': localSelectedRoleId,
                                        'profile_photo': uploadedPhotoUrl,
                                      };

                                      if (passwordController.text.isNotEmpty) {
                                        userData['password'] =
                                            passwordController.text;
                                      }

                                      if (isEditing) {
                                        context.read<UsersBloc>().add(
                                          UpdateUserRequested(
                                            id: user.id,
                                            userData: userData,
                                          ),
                                        );
                                      } else {
                                        context.read<UsersBloc>().add(
                                          CreateUserRequested(
                                            userData: userData,
                                          ),
                                        );
                                      }

                                      Navigator.pop(dialogContext);
                                    }
                                  },
                            child: Text(
                              isEditing ? 'Save changes' : 'Add employee',
                              style: AppShellTokens.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showDeleteConfirmDialog(UserModel user) async {
    final isDark = EmTokens.isDark(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppShellTokens.surface(isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 16, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppShellTokens.dangerBgDark
                            : AppShellTokens.dangerBg,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: isDark
                            ? AppShellTokens.dangerLightText
                            : AppShellTokens.danger,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Remove ${user.fullName}?',
                            style: AppShellTokens.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: EmTokens.ink(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'They lose login access immediately. Their history stays in reports.',
                            style: AppShellTokens.inter(
                              fontSize: 12.5,
                              height: 1.45,
                              color: EmTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: EmTokens.headerRowBg(context),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                  border: Border(
                    top: BorderSide(color: EmTokens.line(context)),
                  ),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        side: BorderSide(color: EmTokens.line(context)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text(
                        'Cancel',
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: EmTokens.ink(context),
                        ),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppShellTokens.danger,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text(
                        'Remove employee',
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) {
      context.read<UsersBloc>().add(DeleteUserRequested(id: user.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 768;

    final authState = context.watch<AuthBloc>().state;
    if (authState is AuthInitial || authState is AuthLoading) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    bool hasAccess = false;
    if (authState is Authenticated) {
      hasAccess = authState.user.permissions.contains("users.read") ||
          authState.user.role.toLowerCase() == 'admin' ||
          authState.user.role.toLowerCase() == 'super admin' ||
          authState.user.role.toLowerCase() == 'telecaller' ||
          authState.user.role.toLowerCase() == 'sales';
    }

    if (!hasAccess) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(CRMSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.gpp_bad_rounded,
                  color: CRMColors.danger,
                  size: 72,
                ),
                const SizedBox(height: CRMSpacing.m),
                Text(
                  "403 - Forbidden",
                  style: CRMTypography.pageTitle.copyWith(
                    color: CRMColors.text,
                  ),
                ),
                const SizedBox(height: CRMSpacing.xs),
                Text(
                  "You do not have permission to view this page.",
                  style: CRMTypography.body.copyWith(
                    color: CRMColors.textSecondary,
                  ),
                ),
                const SizedBox(height: CRMSpacing.xl),
                CRMButton(
                  label: "Back to Dashboard",
                  onPressed: () => Navigator.maybePop(context),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: EmTokens.pageBg(context),
      body: BlocListener<UsersBloc, UsersState>(
        listener: (context, state) {
          if (!mounted) return;
          if (state is UsersOperationSuccess) {
            showEmToast(context, state.message);
            _triggerFetch();
            _fetchPasswordResets();
          } else if (state is UsersError) {
            showEmToast(
              context,
              'Error: ${state.message}',
              isError: true,
            );
          }
        },
        child: SingleChildScrollView(
          clipBehavior: Clip.hardEdge,
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            isMobile ? 14 : 20,
            isMobile ? 16 : 24,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmEntranceItem(index: 0, child: _buildPageHeader()),
              const SizedBox(height: 18),
              EmEntranceItem(index: 1, child: _buildStatisticsRow()),
              const SizedBox(height: 14),
              EmEntranceItem(index: 2, child: _buildLoginOffBanner()),
              const SizedBox(height: 14),
              if (authState is Authenticated &&
                  (authState.user.role == 'Super Admin' ||
                      authState.user.role == 'Admin')) ...[
                EmEntranceItem(index: 3, child: _buildTabBar()),
                const SizedBox(height: 16),
              ],
              if (_activeTabIndex == 1)
                EmEntranceItem(
                  index: 4,
                  child: _buildPasswordResetsTabContent(),
                )
              else ...[
                EmEntranceItem(index: 4, child: _buildSearchAndFiltersCard()),
                const SizedBox(height: 16),
                EmEntranceItem(index: 5, child: _buildEmployeesBody()),
                const SizedBox(height: 18),
                EmEntranceItem(index: 6, child: _buildRoleSummaries()),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<UserModel> _teamWithoutSelf(List<UserModel> users) {
    final authState = context.read<AuthBloc>().state;
    final selfId = authState is Authenticated ? authState.user.id : null;
    return users.where((u) => u.id != selfId).toList();
  }

  void _applyFilters({
    String? roleChip,
    String? loginChip,
    List<RoleModel> roles = const [],
  }) {
    if (!mounted) return;
    final authState = context.read<AuthBloc>().state;
    final isSuperAdmin = authState is Authenticated && authState.user.role == 'Super Admin';
    setState(() {
      if (roleChip != null) {
        _roleChip = roleChip;
        if (roleChip.isEmpty) {
          _selectedRoleId = null;
        } else {
          final match = roles.where((r) => r.name.toLowerCase() == roleChip.toLowerCase());
          _selectedRoleId = match.isEmpty ? null : match.first.id;
        }
      }
      if (loginChip != null) {
        _loginChip = loginChip;
        if (loginChip == '1') {
          _selectedStatus = 'Active';
        } else if (loginChip == '0') {
          _selectedStatus = 'Inactive';
        } else {
          _selectedStatus = 'All';
        }
      }
      if (isSuperAdmin && _roleChip.toLowerCase() == 'admin') {
        _activeTabIndex = 2;
      } else if (_activeTabIndex != 1) {
        _activeTabIndex = 0;
      }
    });
    _triggerFetch();
  }

  void _applyRoleChip(String roleName, List<RoleModel> roles) {
    _applyFilters(roleChip: roleName, roles: roles);
  }

  void _applyLoginChip(String login) {
    _applyFilters(loginChip: login);
  }

  Future<void> _callUser(UserModel user) async {
    final raw = user.mobile?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (raw.isEmpty) return;
    final uri = Uri.parse('tel:$raw');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      AppStatusSnackBar.show(context, message: 'Could not start call', isSuccess: false);
    }
  }

  Widget _buildPageHeader() {
    final authState = context.read<AuthBloc>().state;
    final isSuperAdmin =
        authState is Authenticated && authState.user.role == 'Super Admin';
    final canTree = authState is Authenticated &&
        (authState.user.role == 'Super Admin' ||
            authState.user.role == 'Admin') &&
        _can('page.employees.tree');
    final canLeadAlloc = _can('page.lead_allocation');
    final narrow = MediaQuery.of(context).size.width < 900;

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isSuperAdmin ? 'Users' : 'Employees',
          style: AppShellTokens.inter(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: EmTokens.ink(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Your team, their roles, who can log in, and the work each person is carrying.',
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
      alignment: narrow ? WrapAlignment.start : WrapAlignment.end,
      children: [
        if (canTree)
          OutlinedButton.icon(
            onPressed: () => context.go('/users/tree'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 38),
              foregroundColor: EmTokens.ink(context),
              backgroundColor: EmTokens.panelBg(context),
              side: BorderSide(color: EmTokens.line(context)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            icon: const Icon(Icons.account_tree_rounded, size: 16),
            label: Text(
              isSuperAdmin ? 'User Tree' : 'Employee Tree',
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: EmTokens.ink(context),
              ),
            ),
          ),
        if (canLeadAlloc)
          OutlinedButton(
            onPressed: () => context.go('/admin/lead-allocation'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 38),
              foregroundColor: EmTokens.ink(context),
              backgroundColor: EmTokens.panelBg(context),
              side: BorderSide(color: EmTokens.line(context)),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            child: Text(
              'Lead allocation rules',
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: EmTokens.ink(context),
              ),
            ),
          ),
        if (_can('page.employees.add'))
          FilledButton.icon(
            onPressed: () => _showAddEditUserDialog(),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              backgroundColor: EmTokens.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: Text(
              'Add Employee',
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: title),
        const SizedBox(width: 12),
        actions,
      ],
    );
  }

  Widget _buildStatisticsRow() {
    return BlocBuilder<UsersBloc, UsersState>(
      builder: (context, state) {
        var total = 0;
        var canLogin = 0;
        var sales = 0;
        var tele = 0;
        List<RoleModel> roles = const [];

        if (state is UsersLoaded) {
          roles = state.roles;
          final list = _teamWithoutSelf(state.users);
          total = list.length;
          canLogin = list.where((u) => u.isActive).length;
          sales = list.where((u) => u.roleName.toLowerCase() == 'sales').length;
          tele = list.where((u) => u.roleName.toLowerCase() == 'telecaller').length;
        }

        final width = MediaQuery.of(context).size.width;
        final columns = width >= 900 ? 4 : 2;
        final gap = 11.0;

        final cards = [
          EmKpiCard(
            label: 'Total employees',
            value: '$total',
            hint: 'Everyone on the team',
            dot: EmTokens.gray,
            selected: _roleChip.isEmpty && _loginChip.isEmpty,
            onTap: () => _applyFilters(roleChip: '', loginChip: '', roles: roles),
          ),
          EmKpiCard(
            label: 'Can log in',
            value: '$canLogin',
            hint: '${total - canLogin} with login off',
            dot: EmTokens.greenBright,
            selected: _loginChip == '1' && _roleChip.isEmpty,
            onTap: () => _applyFilters(roleChip: '', loginChip: '1', roles: roles),
          ),
          EmKpiCard(
            label: 'Sales',
            value: '$sales',
            hint: 'Handle leads & site visits',
            dot: EmTokens.green,
            selected: _roleChip == 'Sales',
            onTap: () => _applyFilters(roleChip: 'Sales', loginChip: '', roles: roles),
          ),
          EmKpiCard(
            label: 'Telecallers',
            value: '$tele',
            hint: 'First call on new leads',
            dot: EmTokens.violet,
            selected: _roleChip == 'Telecaller',
            onTap: () => _applyFilters(roleChip: 'Telecaller', loginChip: '', roles: roles),
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final cardW = columns == 1
                ? maxW
                : (maxW - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: cards
                  .map((c) => SizedBox(width: cardW.isFinite ? cardW : maxW, child: c))
                  .toList(),
            );
          },
        );
      },
    );
  }

  Widget _buildLoginOffBanner() {
    return BlocBuilder<UsersBloc, UsersState>(
      builder: (context, state) {
        if (state is! UsersLoaded) return const SizedBox.shrink();
        final off = _teamWithoutSelf(state.users).where((u) => !u.isActive).toList();
        if (off.isEmpty) return const SizedBox.shrink();
        final names = off.map((u) => u.fullName).take(3).join(' and ');
        final more = off.length > 3 ? ' and ${off.length - 3} more' : '';
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: EmLoginOffBanner(
            names: '$names$more',
            onShow: () => _applyFilters(roleChip: '', loginChip: '0', roles: state.roles),
          ),
        );
      },
    );
  }

  Widget _buildSearchAndFiltersCard() {
    return BlocBuilder<UsersBloc, UsersState>(
      builder: (context, state) {
        final roles = state is UsersLoaded ? state.roles : <RoleModel>[];
        final list =
            state is UsersLoaded ? _teamWithoutSelf(state.users) : <UserModel>[];
        final salesN =
            list.where((u) => u.roleName.toLowerCase() == 'sales').length;
        final teleN =
            list.where((u) => u.roleName.toLowerCase() == 'telecaller').length;

        final chips = Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            EmFilterChip(
              label: 'All',
              count: '${list.length}',
              selected: _roleChip.isEmpty,
              onTap: () => _applyRoleChip('', roles),
            ),
            EmFilterChip(
              label: 'Sales',
              count: '$salesN',
              selected: _roleChip == 'Sales',
              onTap: () => _applyRoleChip('Sales', roles),
            ),
            EmFilterChip(
              label: 'Telecallers',
              count: '$teleN',
              selected: _roleChip == 'Telecaller',
              onTap: () => _applyRoleChip('Telecaller', roles),
            ),
            Container(
              width: 1,
              height: 24,
              color: EmTokens.line(context),
              margin: const EdgeInsets.symmetric(horizontal: 4),
            ),
            EmFilterChip(
              label: 'Any login',
              selected: _loginChip.isEmpty,
              onTap: () => _applyLoginChip(''),
            ),
            EmFilterChip(
              label: 'Can log in',
              selected: _loginChip == '1',
              onTap: () => _applyLoginChip('1'),
            ),
            EmFilterChip(
              label: 'Login off',
              selected: _loginChip == '0',
              onTap: () => _applyLoginChip('0'),
            ),
          ],
        );

        Widget searchBox(double width) {
          return SizedBox(
            width: width,
            height: 38,
            child: TextField(
              controller: _searchController,
              style: AppShellTokens.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: EmTokens.ink(context),
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Name, email or phone number',
                hintStyle: AppShellTokens.inter(
                  fontSize: 13.5,
                  color: EmTokens.muted(context),
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 16,
                  color: EmTokens.muted(context),
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.clear_rounded,
                          size: 16,
                          color: EmTokens.muted(context),
                        ),
                        onPressed: () {
                          _searchController.clear();
                          _triggerFetch();
                        },
                      )
                    : null,
                filled: true,
                fillColor: EmTokens.panelBg(context),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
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
                  borderSide: const BorderSide(
                    color: EmTokens.greenBright,
                    width: 1.4,
                  ),
                ),
              ),
              onChanged: (_) => _searchGate.schedule((_) {
                if (mounted) _triggerFetch();
              }),
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 1060) {
              return Row(
                children: [
                  Expanded(child: chips),
                  const SizedBox(width: 12),
                  searchBox(340),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                chips,
                const SizedBox(height: 10),
                searchBox(constraints.maxWidth),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildEmployeesBody() {
    final wide = MediaQuery.of(context).size.width >= 1100;
    if (!wide) {
      return _buildEmployeesTable();
    }
    return BlocBuilder<UsersBloc, UsersState>(
      buildWhen: (prev, next) =>
          next is UsersLoaded || next is UsersLoading || next is UsersError,
      builder: (context, state) {
        if (state is! UsersLoaded) {
          return _buildEmployeesTable();
        }
        final list = _teamWithoutSelf(state.users);
        UserModel? focused;
        if (list.isNotEmpty) {
          for (final u in list) {
            if (u.id == _focusedUserId) {
              focused = u;
              break;
            }
          }
          focused ??= list.first;
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildEmployeesTable()),
            if (focused != null) ...[
              const SizedBox(width: 14),
              SizedBox(
                width: 340,
                child: EmDetailPanel(
                  key: ValueKey('em-det-${focused.id}'),
                  user: focused,
                  canEdit: _can('page.employees.edit'),
                  canDelete: _can('page.employees.delete'),
                  canToggle: _can('page.employees.active_toggle'),
                  canOpen: _can('page.employees.details'),
                  workload: _workloadFor(focused),
                  loadingWorkload: _loadingWorkload,
                  onCall: () => _callUser(focused!),
                  onEdit: () => _showAddEditUserDialog(focused),
                  onOpenProfile: () => _openEmployeePage(focused!),
                  onToggleLogin: (val) {
                    context.read<UsersBloc>().add(
                          ToggleUserStatusRequested(id: focused!.id, isActive: val),
                        );
                  },
                  onResetPassword: () => _showDirectResetPasswordDialog(focused!),
                  onRemove: () => _showDeleteConfirmDialog(focused!),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildRoleSummaries() {
    return BlocBuilder<UsersBloc, UsersState>(
      builder: (context, state) {
        if (state is! UsersLoaded) return const SizedBox.shrink();
        final list = _teamWithoutSelf(state.users);
        final sales = list.where((u) => u.roleName.toLowerCase() == 'sales').toList();
        final tele = list.where((u) => u.roleName.toLowerCase() == 'telecaller').toList();
        final allAdminsCount =
            state.users.where((u) => u.roleName.toLowerCase() == 'admin').length;
        final width = MediaQuery.of(context).size.width;
        final columns = width >= 1100 ? 3 : 1;
        final gap = 14.0;

        final dark = EmTokens.isDark(context);
        final cards = [
          EmRoleSummaryCard(
            title: 'Sales',
            badgeColor: EmTokens.roleColor('Sales', dark: dark),
            badgeBg: EmTokens.roleBg('Sales', dark: dark),
            count: sales.length,
            blurb: 'Own leads after the first call, run site visits and close deals.',
            people: sales,
            onPersonTap: _can('page.employees.details') ? _openEmployeePage : null,
          ),
          EmRoleSummaryCard(
            title: 'Telecallers',
            badgeColor: EmTokens.roleColor('Telecaller', dark: dark),
            badgeBg: EmTokens.roleBg('Telecaller', dark: dark),
            count: tele.length,
            blurb: 'Make the first call on new leads and pass interested ones to sales.',
            people: tele,
            onPersonTap: _can('page.employees.details') ? _openEmployeePage : null,
          ),
          EmRoleSummaryCard(
            title: 'Administrators',
            badgeColor: EmTokens.roleColor('Admin', dark: dark),
            badgeBg: EmTokens.roleBg('Admin', dark: dark),
            count: allAdminsCount,
            blurb: 'Can manage settings, employees and allocation rules.',
            people: const [],
            showPeople: false,
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final cardW = columns == 1
                ? constraints.maxWidth
                : (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: cards.map((c) => SizedBox(width: cardW, child: c)).toList(),
            );
          },
        );
      },
    );
  }

  Widget _buildEmployeesTable() {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 768;

    return BlocBuilder<UsersBloc, UsersState>(
      builder: (context, state) {
        final isLoading = state is UsersLoading || state is UsersInitial;
        List<UserModel> users = [];
        final authState = context.read<AuthBloc>().state;
        auth_model.UserModel? currentUser;
        if (authState is Authenticated) {
          currentUser = authState.user;
        }

        if (state is UsersLoaded) {
          users = state.users;
          final isSuperAdmin =
              currentUser != null && currentUser.role == 'Super Admin';
          if (isSuperAdmin) {
            if (_activeTabIndex == 2) {
              users = users
                  .where((u) => u.roleName.toLowerCase() == 'admin')
                  .toList();
            } else {
              users = users
                  .where((u) => u.roleName.toLowerCase() == 'sales' || u.roleName.toLowerCase() == 'telecaller')
                  .toList();
            }
          } else if (currentUser != null && (currentUser.role == 'Admin' || currentUser.role == 'Telecaller')) {
            // Admins and Telecallers can see and manage Sales and Telecaller users
            users = users
                .where(
                  (u) => u.roleName.toLowerCase() == 'sales' || u.roleName.toLowerCase() == 'telecaller',
                )
                .toList();
          }
        }

        if (isLoading) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (users.isEmpty) {
          final isInactiveFilter = _selectedStatus.toLowerCase() == 'inactive';
          final emptyWorkspace = currentUser != null &&
              currentUser.role == 'Admin' &&
              !isInactiveFilter;
          return Center(
            child: CRMCard(
              elevated: true,
              child: Padding(
                padding: const EdgeInsets.all(CRMSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      isInactiveFilter
                          ? 'No Inactive Employees Found'
                          : emptyWorkspace
                              ? 'No employees in this workspace'
                              : 'No Employees Found',
                      style: CRMTypography.sectionTitle.copyWith(
                        color: CRMColors.textOf(context),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: CRMSpacing.s),
                    Text(
                      isInactiveFilter
                          ? 'Try adjusting your filters or add a new employee profile.'
                          : emptyWorkspace
                              ? 'This admin workspace starts empty. Add Sales and Telecaller users here — they will not see another admin\'s inventory or campaign inbox.'
                              : 'Try adjusting your filters or add a new employee profile.',
                      style: CRMTypography.body.copyWith(
                        color: CRMColors.textSecondaryOf(context),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (isMobile) {
          return Column(
            children: users.map((user) => _buildMobileUserCard(user)).toList(),
          );
        }

        return _buildFullWidthEmployeesTable(
          users: users,
        );
      },
    );
  }

  Widget _buildFullWidthEmployeesTable({
    required List<UserModel> users,
  }) {
    final dark = EmTokens.isDark(context);
    final selectedId = _focusedUserId ?? (users.isNotEmpty ? users.first.id : null);

    Widget headerCell(String label, {TextAlign align = TextAlign.left}) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Text(
          label,
          textAlign: align,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppShellTokens.inter(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: EmTokens.muted(context),
          ),
        ),
      );
    }

    String initialsOf(String name) {
      final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
      if (parts.isEmpty) return '?';
      if (parts.length == 1) return parts.first[0].toUpperCase();
      return (parts.first[0] + parts.last[0]).toUpperCase();
    }

    return Container(
      width: double.infinity,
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
            decoration: BoxDecoration(
              color: EmTokens.headerRowBg(context),
              border: Border(
                bottom: BorderSide(color: EmTokens.line(context)),
              ),
            ),
            child: Row(
              children: [
                Expanded(flex: 4, child: headerCell('EMPLOYEE')),
                Expanded(flex: 2, child: headerCell('ROLE')),
                Expanded(flex: 4, child: headerCell('CONTACT')),
                Expanded(flex: 3, child: headerCell('LOGIN ACCESS')),
                const SizedBox(width: 56),
              ],
            ),
          ),
          for (int i = 0; i < users.length; i++)
            Builder(
              builder: (context) {
                final user = users[i];
                final isSelected = user.id == selectedId;
                final canToggle = _can('page.employees.active_toggle');
                final canEdit = _can('page.employees.edit');
                final canOpen = _can('page.employees.details');
                final hasPhoto =
                    user.profilePhoto != null && user.profilePhoto!.isNotEmpty;

                return Material(
                  color: isSelected
                      ? EmTokens.rowSelectedBg(context)
                      : EmTokens.panelBg(context),
                  child: InkWell(
                    hoverColor: EmTokens.rowHoverBg(context),
                    onTap: () {
                      _focusEmployee(user);
                      if (MediaQuery.of(context).size.width < 1100 && canOpen) {
                        _openEmployeePage(user);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        border: i < users.length - 1
                            ? Border(
                                bottom: BorderSide(color: EmTokens.soft(context)),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          // EMPLOYEE
                          Expanded(
                            flex: 4,
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: EmTokens.roleBg(user.roleName, dark: dark),
                                    shape: BoxShape.circle,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  alignment: Alignment.center,
                                  child: hasPhoto
                                      ? CrmNetworkImage(
                                          url: user.profilePhoto!,
                                          width: 34,
                                          height: 34,
                                          fit: BoxFit.cover,
                                        )
                                      : Text(
                                          initialsOf(user.fullName),
                                          style: AppShellTokens.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: EmTokens.roleColor(
                                              user.roleName,
                                              dark: dark,
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        user.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppShellTokens.inter(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: EmTokens.ink(context),
                                        ),
                                      ),
                                      Text(
                                        user.roleName,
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
                          // ROLE
                          Expanded(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: EmRoleBadge(role: user.roleName),
                            ),
                          ),
                          // CONTACT (Email + Mobile stacked)
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  user.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppShellTokens.inter(
                                    fontSize: 12,
                                    color: EmTokens.ink2(context),
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  user.mobile?.isNotEmpty == true ? user.mobile! : '—',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppShellTokens.inter(
                                    fontSize: 12,
                                    color: EmTokens.ink2(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // LOGIN ACCESS (.tgl + text)
                          Expanded(
                            flex: 3,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                EmToggleSwitch(
                                  key: ValueKey('em-login-table-${user.id}'),
                                  value: user.isActive,
                                  onChanged: !canToggle
                                      ? null
                                      : (val) {
                                          context.read<UsersBloc>().add(
                                            ToggleUserStatusRequested(
                                              id: user.id,
                                              isActive: val,
                                            ),
                                          );
                                        },
                                ),
                                const SizedBox(width: 9),
                                Flexible(
                                  child: Text(
                                    user.isActive ? 'Can log in' : 'Login off',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppShellTokens.inter(
                                      fontSize: 12.5,
                                      fontWeight: user.isActive
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: user.isActive
                                          ? (dark
                                              ? AppShellTokens.emeraldLightText
                                              : EmTokens.green)
                                          : EmTokens.muted(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // ACTIONS (.ibtn)
                          SizedBox(
                            width: 56,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: canEdit
                                  ? Tooltip(
                                      message: 'Edit details',
                                      child: InkWell(
                                        onTap: () => _showAddEditUserDialog(user),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          width: 33,
                                          height: 33,
                                          decoration: BoxDecoration(
                                            color: EmTokens.panelBg(context),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: EmTokens.line(context),
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.edit_outlined,
                                            size: 15,
                                            color: EmTokens.ink2(context),
                                          ),
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildMobileUserCard(UserModel user) {
    final dark = EmTokens.isDark(context);
    final hasPhoto = user.profilePhoto != null && user.profilePhoto!.isNotEmpty;
    final parts = user.fullName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? '?'
        : (parts.length == 1
            ? parts.first[0].toUpperCase()
            : (parts.first[0] + parts.last[0]).toUpperCase());

    final cardContent = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EmTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EmTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: EmTokens.roleBg(user.roleName, dark: dark),
                  shape: BoxShape.circle,
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: hasPhoto
                    ? CrmNetworkImage(
                        url: user.profilePhoto!,
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                      )
                    : Text(
                        initials,
                        style: AppShellTokens.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: EmTokens.roleColor(user.roleName, dark: dark),
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        color: EmTokens.ink(context),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        color: EmTokens.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              EmRoleBadge(role: user.roleName),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: EmTokens.soft(context), height: 1),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.phone_outlined,
                    size: 14,
                    color: EmTokens.muted(context),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    user.mobile?.isNotEmpty == true ? user.mobile! : '—',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      color: EmTokens.ink2(context),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EmToggleSwitch(
                    value: user.isActive,
                    onChanged: !_can('page.employees.active_toggle')
                        ? null
                        : (val) {
                            context.read<UsersBloc>().add(
                              ToggleUserStatusRequested(id: user.id, isActive: val),
                            );
                          },
                  ),
                  const SizedBox(width: 8),
                  Text(
                    user.isActive ? 'Can log in' : 'Login off',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: user.isActive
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
          const SizedBox(height: 10),
          Divider(color: EmTokens.soft(context), height: 1),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 4,
            children: [
              if (_can('page.employees.details'))
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 34)),
                  onPressed: () => _openEmployeePage(user),
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: EmTokens.green,
                    size: 16,
                  ),
                  label: Text(
                    'Open',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: EmTokens.green,
                    ),
                  ),
                ),
              if (_can('page.employees.edit'))
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 34)),
                  onPressed: () => _showAddEditUserDialog(user),
                  icon: Icon(
                    Icons.edit_outlined,
                    color: EmTokens.ink2(context),
                    size: 15,
                  ),
                  label: Text(
                    'Edit',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: EmTokens.ink2(context),
                    ),
                  ),
                ),
              if (_can('page.employees.delete'))
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 34)),
                  onPressed: () => _showDeleteConfirmDialog(user),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: EmTokens.redText,
                    size: 15,
                  ),
                  label: Text(
                    'Delete',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: EmTokens.redText,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openEmployeePage(user),
        child: cardContent,
      ),
    );
  }

  void _showDirectResetPasswordDialog(UserModel user) {
    final formKey = GlobalKey<FormState>();
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscurePassword = true;
    bool obscureConfirm = true;
    final isDark = EmTokens.isDark(context);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: AppShellTokens.surface(isDark),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: EmTokens.line(context)),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Reset password for ${user.fullName}',
                          style: AppShellTokens.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: EmTokens.ink(context),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${user.email} (${user.roleName})',
                          style: AppShellTokens.inter(
                            fontSize: 12.5,
                            color: EmTokens.muted(context),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: passwordController,
                          obscureText: obscurePassword,
                          style: AppShellTokens.inter(
                            fontSize: 13,
                            color: EmTokens.ink(context),
                          ),
                          decoration: InputDecoration(
                            labelText: 'New password *',
                            hintText: 'Min 8 characters',
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 18,
                              ),
                              onPressed: () => setState(
                                () => obscurePassword = !obscurePassword,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Password is required';
                            }
                            if (val.length < 8) {
                              return 'Minimum 8 characters required';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: confirmController,
                          obscureText: obscureConfirm,
                          style: AppShellTokens.inter(
                            fontSize: 13,
                            color: EmTokens.ink(context),
                          ),
                          decoration: InputDecoration(
                            labelText: 'Confirm password *',
                            hintText: 'Re-enter new password',
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureConfirm
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 18,
                              ),
                              onPressed: () => setState(
                                () => obscureConfirm = !obscureConfirm,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Confirm password is required';
                            }
                            if (val != passwordController.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                side: BorderSide(color: EmTokens.line(context)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              child: Text(
                                'Cancel',
                                style: AppShellTokens.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: EmTokens.ink(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () {
                                if (formKey.currentState?.validate() ?? false) {
                                  context.read<UsersBloc>().add(
                                        UpdateUserRequested(
                                          id: user.id,
                                          userData: {
                                            'full_name': user.fullName,
                                            'email': user.email,
                                            'mobile': user.mobile ?? '',
                                            'role_id': user.roleId,
                                            'password': passwordController.text,
                                          },
                                        ),
                                      );
                                  Navigator.pop(dialogContext);
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: EmTokens.green,
                                minimumSize: const Size(0, 38),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                              child: Text(
                                'Update password',
                                style: AppShellTokens.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showResetPasswordDialog(dynamic request) {
    final formKey = GlobalKey<FormState>();
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscurePassword = true;
    bool obscureConfirm = true;
    bool isSaving = false;
    final displayRole = (request['displayRole'] ?? request['roleName'] ?? 'Employee').toString();
    final employeeId = (request['employeeId'] ?? '').toString();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              backgroundColor: CRMColors.surfaceElevatedOf(context),
              elevation: 8,
              shadowColor: CRMColors.shadow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(CRMBorderRadius.dialog),
                side: BorderSide(
                  color: CRMColors.borderOf(context).withValues(alpha: 0.5),
                  width: 0.5,
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.all(CRMSpacing.l),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Update Password for ${request['userName']}",
                          style: CRMTypography.sectionTitle.copyWith(
                            color: CRMColors.textOf(context),
                          ),
                        ),
                        const SizedBox(height: CRMSpacing.xs),
                        Text(
                          "${employeeId.isNotEmpty ? '$employeeId • ' : ''}${request['userEmail']} ($displayRole)",
                          style: CRMTypography.caption.copyWith(
                            color: CRMColors.textSecondaryOf(context),
                          ),
                        ),
                        const SizedBox(height: CRMSpacing.l),

                        CRMTextField(
                          controller: passwordController,
                          labelText: 'New Password *',
                          hintText: 'Min 8 characters with letters and numbers',
                          prefixIcon: Icons.lock_rounded,
                          obscureText: obscurePassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: CRMColors.textMuted,
                              size: 20,
                            ),
                            onPressed: () {
                              setState(() {
                                obscurePassword = !obscurePassword;
                              });
                            },
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return "Password required";
                            }
                            if (val.length < 8 ||
                                !RegExp(r'[A-Za-z]').hasMatch(val) ||
                                !RegExp(r'\d').hasMatch(val)) {
                              return "Min 8 chars with at least one letter and one number";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: CRMSpacing.m),

                        CRMTextField(
                          controller: confirmController,
                          labelText: 'Confirm Password *',
                          hintText: 'Re-enter new password',
                          prefixIcon: Icons.lock_outline_rounded,
                          obscureText: obscureConfirm,
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: CRMColors.textMuted,
                              size: 20,
                            ),
                            onPressed: () {
                              setState(() {
                                obscureConfirm = !obscureConfirm;
                              });
                            },
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return "Confirm password is required";
                            }
                            if (val != passwordController.text) {
                              return "Passwords do not match";
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: CRMSpacing.xl),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            CRMButton(
                              label: 'Cancel',
                              variant: CRMButtonVariant.outline,
                              onPressed: isSaving
                                  ? null
                                  : () => Navigator.pop(dialogContext),
                            ),
                            const SizedBox(width: CRMSpacing.s),
                            CRMButton(
                              label: 'Update Password',
                              variant: CRMButtonVariant.primary,
                              isLoading: isSaving,
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      if (formKey.currentState?.validate() ??
                                          false) {
                                        setState(() {
                                          isSaving = true;
                                        });
                                        try {
                                          final newPassword =
                                              passwordController.text;
                                          await DioClient.dio.post(
                                            '/users/password-resets/${request['id']}/resolve',
                                            data: {
                                              'newPassword': newPassword,
                                              'userId': request['userId'],
                                              'email': request['userEmail'],
                                            },
                                          );

                                          if (dialogContext.mounted) {
                                            Navigator.pop(dialogContext);
                                          }

                                          if (mounted) {
                                            AppStatusSnackBar.show(
                                              this.context,
                                              message:
                                                  "Password updated and employee notified.",
                                              isSuccess: true,
                                            );
                                          }

                                          _fetchPasswordResets();
                                          _triggerFetch();
                                        } catch (e) {
                                          setState(() {
                                            isSaving = false;
                                          });
                                          String errorMsg =
                                              'Failed to update password. Please try again.';
                                          if (e is DioException) {
                                            errorMsg =
                                                e.response?.data['message'] ??
                                                e.message ??
                                                errorMsg;
                                          }
                                          if (mounted) {
                                            AppStatusSnackBar.show(
                                              this.context,
                                              message: "Error: $errorMsg",
                                              isSuccess: false,
                                            );
                                          }
                                        }
                                      }
                                    },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTabBar() {
    final authState = context.read<AuthBloc>().state;
    final isSuperAdmin =
        authState is Authenticated && authState.user.role == 'Super Admin';
    final usersState = context.watch<UsersBloc>().state;
    final empCount =
        usersState is UsersLoaded ? _teamWithoutSelf(usersState.users).length : 0;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: EmTokens.line(context)),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildTabItem(
              0,
              isSuperAdmin ? 'Users' : 'Employees',
              badgeCount: empCount,
              badgeColor: EmTokens.green,
            ),
            const SizedBox(width: 28),
            _buildTabItem(
              1,
              'Password requests',
              badgeCount: _passwordResets.where((r) {
                final st = (r['rawStatus'] ?? r['status'] ?? 'pending').toString().toLowerCase();
                return st == 'pending' || st == 'waiting';
              }).length,
              badgeColor: _passwordResets.any((r) {
                final st = (r['rawStatus'] ?? r['status'] ?? 'pending').toString().toLowerCase();
                return st == 'pending' || st == 'waiting';
              })
                  ? EmTokens.redText
                  : EmTokens.soft(context),
              badgeTextColor: _passwordResets.any((r) {
                final st = (r['rawStatus'] ?? r['status'] ?? 'pending').toString().toLowerCase();
                return st == 'pending' || st == 'waiting';
              })
                  ? Colors.white
                  : EmTokens.muted(context),
              showZeroBadge: true,
            ),
            if (isSuperAdmin) ...[
              const SizedBox(width: 28),
              _buildTabItem(2, 'Administrators'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(
    int index,
    String label, {
    int badgeCount = 0,
    Color badgeColor = EmTokens.green,
    Color badgeTextColor = Colors.white,
    bool showZeroBadge = false,
  }) {
    final isSelected = _activeTabIndex == index;
    final dark = EmTokens.isDark(context);
    final activeText = dark ? AppShellTokens.emeraldLightText : EmTokens.green;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _activeTabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? EmTokens.green : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? activeText : EmTokens.muted(context),
                ),
              ),
              if (badgeCount > 0 || showZeroBadge) ...[
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: AppShellTokens.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeTextColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordResetsTabContent() {
    final dark = EmTokens.isDark(context);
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
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Password requests',
                        style: AppShellTokens.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: EmTokens.ink(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'People who can’t log in and asked for a new password',
                        style: AppShellTokens.inter(
                          fontSize: 12,
                          color: EmTokens.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: EmTokens.muted(context),
                  ),
                  tooltip: 'Refresh Requests',
                  onPressed: _fetchPasswordResets,
                ),
              ],
            ),
          ),
          Divider(color: EmTokens.line(context), height: 1),
          if (_isLoadingResets)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_passwordResets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
              child: Center(
                child: Column(
                  children: [
                    Text(
                      'No requests',
                      style: AppShellTokens.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: EmTokens.ink(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Password change requests submitted by Salesperson and Telecaller employees will appear here.',
                      textAlign: TextAlign.center,
                      style: AppShellTokens.inter(
                        fontSize: 12.5,
                        color: EmTokens.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  color: EmTokens.soft(context),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 28,
                        child: Text(
                          'EMPLOYEE',
                          style: AppShellTokens.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: EmTokens.muted(context),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 24,
                        child: Text(
                          'REQUESTED',
                          style: AppShellTokens.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: EmTokens.muted(context),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 24,
                        child: Text(
                          'REASON',
                          style: AppShellTokens.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: EmTokens.muted(context),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 12,
                        child: Text(
                          'STATUS',
                          style: AppShellTokens.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: EmTokens.muted(context),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 130,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'ACTION',
                            style: AppShellTokens.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                              color: EmTokens.muted(context),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _passwordResets.length,
                  separatorBuilder: (context, index) =>
                      Divider(color: EmTokens.soft(context), height: 1),
                  itemBuilder: (context, index) {
                    final r = _passwordResets[index];
                    final userName = (r['userName'] ?? '').toString();
                    final roleName =
                        (r['displayRole'] ?? r['roleName'] ?? 'Salesperson')
                            .toString();
                    final reason = (r['reason'] ?? '').toString().trim();
                    final createdAtStr = (r['createdAt'] ?? '').toString();
                    final resolvedAtStr = (r['resolvedAt'] ?? '').toString();
                    final rawStatus = (r['rawStatus'] ?? r['status'] ?? 'pending')
                        .toString()
                        .toLowerCase();
                    final isDone = rawStatus == 'completed' || rawStatus == 'reset done';
                    final isRejected = rawStatus == 'rejected';
                    final isWaiting = !isDone && !isRejected;

                    String requestedDisplay = '—';
                    try {
                      if (createdAtStr.isNotEmpty) {
                        final dt = DateTime.parse(createdAtStr).toLocal();
                        requestedDisplay = DateFormat('d MMM yyyy, h:mm a').format(dt);
                      }
                    } catch (_) {}

                    String resolvedDisplay = '';
                    try {
                      if (resolvedAtStr.isNotEmpty) {
                        final dt = DateTime.parse(resolvedAtStr).toLocal();
                        resolvedDisplay = DateFormat('d MMM yyyy, h:mm a').format(dt);
                      }
                    } catch (_) {}

                    final initials = userName.trim().isEmpty
                        ? 'U'
                        : userName
                            .trim()
                            .split(RegExp(r'\s+'))
                            .map((e) => e.isNotEmpty ? e[0] : '')
                            .take(2)
                            .join()
                            .toUpperCase();

                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 28,
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: EmTokens.roleBg(roleName, dark: dark),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    initials,
                                    style: AppShellTokens.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: EmTokens.roleColor(roleName, dark: dark),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        userName,
                                        style: AppShellTokens.inter(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: EmTokens.ink(context),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        roleName,
                                        style: AppShellTokens.inter(
                                          fontSize: 11.5,
                                          color: EmTokens.muted(context),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 24,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  requestedDisplay,
                                  style: AppShellTokens.inter(
                                    fontSize: 12.5,
                                    color: EmTokens.ink(context),
                                  ),
                                ),
                                if (resolvedDisplay.isNotEmpty)
                                  Text(
                                    'Reset: $resolvedDisplay',
                                    style: AppShellTokens.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF047857),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 24,
                            child: Text(
                              reason.isNotEmpty ? reason : 'Forgot password (login / profile)',
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                color: EmTokens.ink2(context),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            flex: 12,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: isDone
                                      ? const Color(0xFFECFDF5)
                                      : isRejected
                                          ? const Color(0xFFFEF2F2)
                                          : (dark ? EmTokens.amberBgDark : EmTokens.amberBg),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isDone
                                        ? const Color(0xFFA7F3D0)
                                        : isRejected
                                            ? const Color(0xFFFECACA)
                                            : (dark ? EmTokens.amberLineDark : EmTokens.amberLine),
                                  ),
                                ),
                                child: Text(
                                  isDone
                                      ? 'Reset done'
                                      : isRejected
                                          ? 'Rejected'
                                          : 'Waiting',
                                  style: AppShellTokens.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isDone
                                        ? const Color(0xFF047857)
                                        : isRejected
                                            ? const Color(0xFFDC2626)
                                            : (dark ? EmTokens.amberDeepDark : EmTokens.amberInk),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 130,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: isWaiting
                                  ? FilledButton(
                                      onPressed: () => _showResetPasswordDialog(r),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: EmTokens.green,
                                        minimumSize: const Size(0, 32),
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(7),
                                        ),
                                      ),
                                      child: Text(
                                        'Reset password',
                                        style: AppShellTokens.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    )
                                  : Text(
                                      '—',
                                      style: AppShellTokens.inter(
                                        fontSize: 13,
                                        color: EmTokens.muted(context),
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _openEmployeePage(UserModel user) {
    setState(() => _focusedUserId = user.id);
    if (!_can('page.employees.details')) return;
    context.push('/users/${user.id}');
  }

  void _focusEmployee(UserModel user) {
    setState(() => _focusedUserId = user.id);
  }


  Future<void> _pickAndUploadPhoto(
    StateSetter dialogSetState,
    Function(String) onUploaded,
  ) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (pickedFile == null) return;

    dialogSetState(() {
      _isUploadingPhoto = true;
    });

    try {
      final String fileExt = pickedFile.name.contains('.')
          ? pickedFile.name.split('.').last.toLowerCase()
          : 'jpg';
      String mimeType = 'image/jpeg';
      if (fileExt == 'png') {
        mimeType = 'image/png';
      } else if (fileExt == 'webp') {
        mimeType = 'image/webp';
      } else if (fileExt == 'gif') {
        mimeType = 'image/gif';
      } else if (fileExt == 'bmp') {
        mimeType = 'image/bmp';
      } else if (fileExt == 'heic') {
        mimeType = 'image/heic';
      } else if (fileExt == 'avif') {
        mimeType = 'image/avif';
      }

      final bytes = await pickedFile.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        throw Exception("Image size must be less than 5 MB.");
      }

      String? uploadedUrl;
      final String filename = pickedFile.name.isNotEmpty
          ? pickedFile.name
          : 'profile_photo.$fileExt';

      // 1. Try Cloudinary direct signed upload
      try {
        uploadedUrl = await CloudinaryUploader.upload(
          bytes: bytes,
          filename: filename,
          mimeType: mimeType,
          resourceType: 'image',
          folder: 'profiles',
          fallbackEndpoint: '/users/upload-profile?updateSelf=false',
        );
      } catch (cloudErr) {
        if (kDebugMode) {
          print('⚠️ Cloudinary direct upload failed, attempting direct backend upload: $cloudErr');
        }
      }

      // 2. Fallback to direct backend upload if needed
      if (uploadedUrl == null || uploadedUrl.isEmpty) {
        final multipartFile = MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        );

        final formData = FormData.fromMap({'file': multipartFile});

        Response? response;
        int retries = 3;
        while (retries > 0) {
          try {
            response = await DioClient.dio.post(
              '/users/upload-profile?updateSelf=false',
              data: formData,
            );
            break;
          } catch (e) {
            retries--;
            if (retries == 0) rethrow;
            await Future.delayed(const Duration(milliseconds: 500));
          }
        }

        if (response != null && response.data != null) {
          final data = response.data['data'];
          if (data is Map) {
            uploadedUrl = data['url'] ?? data['publicUrl'];
          }
        }
      }

      if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
        onUploaded(uploadedUrl);
      } else {
        throw Exception("Upload succeeded but failed to retrieve image URL.");
      }
    } catch (e) {
      String errorMsg = 'Failed to upload photo.';
      if (e is DioException) {
        errorMsg = e.response?.data['message'] ?? e.message ?? errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString().replaceAll("Exception: ", "");
      }
      if (mounted) {
        AppStatusSnackBar.show(
          context,
          message: errorMsg,
          isSuccess: false,
        );
      }
    } finally {
      dialogSetState(() {
        _isUploadingPhoto = false;
      });
    }
  }
}
