import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_constants.dart';
import '../../../core/api/dio_client.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../integration/services/integration_service.dart';
import '../widgets/lead_allocation_config_widgets.dart';

enum _ToastTone { neutral, success, info, warning, error }

class LeadAllocationConfigScreen extends StatefulWidget {
  final Future<Map<String, dynamic>> Function()? onFetchConfig;
  final Future<void> Function(String role)? onSetRole;
  final Future<Map<String, dynamic>?> Function(Map<String, dynamic> payload)?
      onAssignUser;
  final Future<void> Function(String allocationId, bool isEnabled)?
      onToggleAlloc;
  final Future<void> Function(String allocationId)? onDeleteAlloc;
  final Future<String?> Function(String userId, bool isEnabled)?
      onToggleUserAvail;
  final Future<List<Map<String, dynamic>>> Function(
    String sourceCampaignId,
    String targetCampaignId,
  )? onCopyAlloc;

  const LeadAllocationConfigScreen({
    super.key,
    this.onFetchConfig,
    this.onSetRole,
    this.onAssignUser,
    this.onToggleAlloc,
    this.onDeleteAlloc,
    this.onToggleUserAvail,
    this.onCopyAlloc,
  });

  @override
  State<LeadAllocationConfigScreen> createState() =>
      _LeadAllocationConfigScreenState();
}

class _LeadAllocationConfigScreenState
    extends State<LeadAllocationConfigScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  // Target role: 'Telecaller', 'Sales', or 'NONE'
  String _targetRole = 'Telecaller';
  // Role being planned/configured when _targetRole == 'NONE': 'Sales' or 'Telecaller'
  String _planningRole = 'Sales';
  bool _isUpdatingRole = false;

  // View selected when both routing modes are OFF ('Sales' vs 'Telecaller')
  bool _manualPlanningSalesView = true;

  // Dynamic campaigns & connections fetched from DB
  List<Map<String, dynamic>> _campaigns = [];
  List<Map<String, dynamic>> _telecallers = [];
  List<Map<String, dynamic>> _salespersons = [];

  // Granular allocations: [{ id, role, campaign_id, category_name, user_id, is_enabled, user_name }]
  List<Map<String, dynamic>> _categoryAllocations = [];

  // In-flight saving ids for toggles, assignments, copies, and deletions
  final Set<String> _pendingActionIds = {};

  // Search filter query & focus tracking
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _searchFocused = false;

  final ScrollController _salesPoolScrollController = ScrollController();
  final ScrollController _telecallerPoolScrollController = ScrollController();
  final ScrollController _mobileSalesPoolScrollController = ScrollController();
  final ScrollController _mobileTelecallerPoolScrollController =
      ScrollController();

  // Anchor keys for .lc-pick animated popover positioning
  final Map<String, GlobalKey> _pickerAnchorKeys = {};

  // Standard property categories for Salesperson
  static const List<Map<String, dynamic>> _salesPropertyCategories = [
    {
      'id': 'Residential',
      'name': 'Residential',
      'icon': Icons.home_outlined,
      'color': Color(0xFF6366F1),
    },
    {
      'id': 'Commercial',
      'name': 'Commercial',
      'icon': Icons.business_outlined,
      'color': Color(0xFFF59E0B),
    },
    {
      'id': 'Land & Plot',
      'name': 'Land & Plot',
      'icon': Icons.terrain_outlined,
      'color': Color(0xFF10B981),
    },
    {
      'id': 'Industrial',
      'name': 'Industrial',
      'icon': Icons.factory_outlined,
      'color': Color(0xFFEC4899),
    },
  ];

  GlobalKey _anchorKeyFor(String key) =>
      _pickerAnchorKeys.putIfAbsent(key, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_handleSearchFocus);
    _loadConfig();
  }

  void _handleSearchFocus() {
    if (mounted) {
      setState(() => _searchFocused = _searchFocusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    LcQuickAssignPopover.dismiss();
    _searchFocusNode.removeListener(_handleSearchFocus);
    _searchFocusNode.dispose();
    _searchController.dispose();
    _salesPoolScrollController.dispose();
    _telecallerPoolScrollController.dispose();
    _mobileSalesPoolScrollController.dispose();
    _mobileTelecallerPoolScrollController.dispose();
    super.dispose();
  }

  void _showToast(String message, {_ToastTone tone = _ToastTone.neutral}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    IconData icon;
    Color iconColor;
    Color bg;
    switch (tone) {
      case _ToastTone.success:
        icon = Icons.check_circle_rounded;
        iconColor = const Color(0xFF34D399);
        bg = const Color(0xFF111827);
        break;
      case _ToastTone.info:
        icon = Icons.info_rounded;
        iconColor = const Color(0xFF60A5FA);
        bg = const Color(0xFF111827);
        break;
      case _ToastTone.warning:
        icon = Icons.warning_amber_rounded;
        iconColor = const Color(0xFFFBBF24);
        bg = const Color(0xFF111827);
        break;
      case _ToastTone.error:
        icon = Icons.error_outline_rounded;
        iconColor = const Color(0xFFFCA5A5);
        bg = const Color(0xFF991B1B);
        break;
      case _ToastTone.neutral:
        icon = Icons.check_rounded;
        iconColor = const Color(0xFF10B981);
        bg = const Color(0xFF111827);
        break;
    }

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: bg,
        elevation: 6,
        duration: Duration(milliseconds: tone == _ToastTone.error ? 3200 : 2200),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        content: Row(
          children: [
            Icon(icon, size: 17, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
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

  Future<void> _loadConfig() async {
    LcQuickAssignPopover.dismiss();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      Map<String, dynamic> data;
      if (widget.onFetchConfig != null) {
        data = await widget.onFetchConfig!();
      } else {
        final res = await DioClient.dio.get(ApiConstants.adminAllocationConfig);
        final rawData = res.data is Map ? (res.data['data'] ?? res.data) : null;
        data = rawData is Map
            ? Map<String, dynamic>.from(rawData)
            : <String, dynamic>{};
      }

      final rawTargetRole = (data['targetRole'] ?? 'NONE').toString().trim();
      final rawCampaigns = (data['campaigns'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final rawTelecallers = (data['telecallers'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((u) => (u['role'] ?? '').toString().toLowerCase() == 'telecaller')
          .toList();
      final rawSalespersons = (data['salespersons'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((u) {
        final r = (u['role'] ?? '').toString().toLowerCase();
        return r == 'sales' || r == 'salesperson';
      }).toList();
      final rawCategoryAllocations =
          (data['categoryAllocations'] as List<dynamic>? ?? [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();

      if (!mounted) return;
      setState(() {
        if (rawTargetRole.toLowerCase() == 'sales') {
          _targetRole = 'Sales';
          _planningRole = 'Sales';
        } else if (rawTargetRole.toLowerCase() == 'telecaller') {
          _targetRole = 'Telecaller';
          _planningRole = 'Telecaller';
        } else {
          _targetRole = 'NONE';
        }
        IntegrationService().setLastTargetRole(_targetRole);

        _campaigns = rawCampaigns;
        _telecallers = rawTelecallers;
        _salespersons = rawSalespersons;
        _categoryAllocations =
            List<Map<String, dynamic>>.from(rawCategoryAllocations);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load allocation configuration: $e';
      });
    }
  }

  /// Toggle interaction rules:
  /// - Both can be OFF simultaneously (_targetRole = 'NONE')
  /// - Both cannot be ON at the same time
  /// - Tapping active toggle turns it OFF (_targetRole = 'NONE')
  /// - Tapping inactive toggle turns it ON and the other OFF
  Future<void> _handleToggleRole(String toggledRole) async {
    if (_isUpdatingRole) return;
    LcQuickAssignPopover.dismiss();

    final String newRole = (_targetRole == toggledRole) ? 'NONE' : toggledRole;

    setState(() {
      _isUpdatingRole = true;
    });

    try {
      if (widget.onSetRole != null) {
        await widget.onSetRole!(newRole);
      } else {
        await DioClient.dio.post(
          ApiConstants.adminAllocationConfigRole,
          data: {'role': newRole},
        );
        IntegrationService().setLastTargetRole(newRole);
      }

      if (!mounted) return;
      setState(() {
        _targetRole = newRole;
        if (newRole == 'Sales') {
          _manualPlanningSalesView = true;
        } else if (newRole == 'Telecaller') {
          _manualPlanningSalesView = false;
        }
        _isUpdatingRole = false;
      });

      if (newRole == 'Sales') {
        _showToast(
          'Salesperson routing is ON. Direct leads route by category.',
          tone: _ToastTone.success,
        );
      } else if (newRole == 'Telecaller') {
        _showToast(
          'Telecaller routing is ON. Campaign leads route to Telecallers.',
          tone: _ToastTone.info,
        );
      } else {
        _showToast(
          'Routing turned off. Leads wait in queue while planning stays live.',
          tone: _ToastTone.warning,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUpdatingRole = false;
      });
      _showToast('Failed to update allocation mode: $e', tone: _ToastTone.error);
    }
  }

  List<Map<String, dynamic>> _getAssignedAllocations(
    String role,
    String campaignId,
    String categoryName,
  ) {
    final targetRole = role.toUpperCase();
    final targetCamp = campaignId.trim().toUpperCase();
    final targetCat = categoryName.trim().toUpperCase();

    return _categoryAllocations.where((a) {
      final aRole = (a['role'] ?? '').toString().toUpperCase();
      final aCamp = (a['campaign_id'] ?? '').toString().toUpperCase();
      final aCat = (a['category_name'] ?? '').toString().toUpperCase();
      return aRole == targetRole && aCamp == targetCamp && aCat == targetCat;
    }).toList();
  }

  Future<void> _assignUserToCategory({
    required String role,
    required String campaignId,
    required String categoryName,
    required Map<String, dynamic> user,
  }) async {
    final userId = user['id']?.toString() ?? '';
    final userName = user['name']?.toString() ?? 'User';
    if (userId.isEmpty) return;

    final existing = _getAssignedAllocations(role, campaignId, categoryName);
    final alreadyAssigned =
        existing.any((a) => a['user_id']?.toString() == userId);
    if (alreadyAssigned) {
      _showToast(
        '$userName is already assigned here.',
        tone: _ToastTone.warning,
      );
      return;
    }

    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final tempRecord = {
      'id': tempId,
      'role': role,
      'campaign_id': campaignId,
      'category_name': categoryName,
      'user_id': userId,
      'user_name': userName,
      'is_enabled': true,
    };

    setState(() {
      _categoryAllocations.add(tempRecord);
      _pendingActionIds.add(tempId);
    });

    try {
      Map<String, dynamic>? saved;
      final payload = {
        'role': role,
        'campaignId': campaignId,
        'categoryName': categoryName,
        'userId': userId,
        'isEnabled': true,
      };
      if (widget.onAssignUser != null) {
        saved = await widget.onAssignUser!(payload);
      } else {
        final res = await DioClient.dio.post(
          ApiConstants.adminAllocationCategoryAllocation,
          data: payload,
        );
        final resPayload = res.data is Map ? res.data as Map : {};
        final savedData =
            resPayload['data'] is Map ? resPayload['data'] as Map : resPayload;
        saved = savedData.isNotEmpty
            ? Map<String, dynamic>.from(savedData)
            : null;
      }

      if (!mounted) return;
      final Map<String, dynamic>? savedRecord = saved;
      if (savedRecord != null) {
        setState(() {
          _categoryAllocations.removeWhere(
            (a) =>
                a['id'] == tempId ||
                a['id'] == savedRecord['id'] ||
                (a['user_id']?.toString() == userId &&
                    a['role']?.toString().toUpperCase() == role.toUpperCase() &&
                    a['campaign_id']?.toString().toUpperCase() ==
                        campaignId.toUpperCase() &&
                    a['category_name']?.toString().toUpperCase() ==
                        categoryName.toUpperCase()),
          );
          _categoryAllocations.add({
            ...savedRecord,
            'user_name': userName,
          });
          _pendingActionIds.remove(tempId);
        });
      } else {
        setState(() => _pendingActionIds.remove(tempId));
        await _loadConfig();
      }
      _showToast('$userName assigned', tone: _ToastTone.success);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _categoryAllocations.removeWhere((a) => a['id'] == tempId);
        _pendingActionIds.remove(tempId);
      });
      _showToast('Failed to assign $userName: $e', tone: _ToastTone.error);
    }
  }

  int _salesAllocationCount(String campaignId) {
    final camp = campaignId.trim().toUpperCase();
    return _categoryAllocations.where((a) {
      return (a['role'] ?? '').toString().toUpperCase() == 'SALES' &&
          (a['campaign_id'] ?? '').toString().toUpperCase() == camp;
    }).length;
  }

  Future<void> _showSameAsDialog(
    String targetCampaignId,
    String targetCampaignName,
  ) async {
    LcQuickAssignPopover.dismiss();
    final sources = _campaigns
        .where(
          (c) =>
              (c['id'] ?? '').toString().trim().toUpperCase() !=
              targetCampaignId.trim().toUpperCase(),
        )
        .toList();
    String? selectedId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          String selectedName = '';
          for (final c in sources) {
            if ((c['id'] ?? '').toString() == selectedId) {
              selectedName = c['name']?.toString() ?? selectedId!;
            }
          }
          return AlertDialog(
            backgroundColor: AppShellTokens.surface(isDark),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AppShellTokens.border(isDark)),
            ),
            title: Text(
              'Same As — $targetCampaignName',
              style: AppShellTokens.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select a campaign to copy its Salesperson allocation from.',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      color: AppShellTokens.textMuted(isDark),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (sources.isEmpty)
                    Text(
                      'No other campaign is available.',
                      style: AppShellTokens.inter(
                        fontSize: 12.5,
                        color: const Color(0xFFDC2626),
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: SingleChildScrollView(
                        child: Column(
                          children: sources.map((c) {
                            final id = (c['id'] ?? '').toString();
                            final name = c['name']?.toString() ?? id;
                            final count = _salesAllocationCount(id);
                            final hasAssignments = count > 0;
                            final isSelected = selectedId == id;
                            return ListTile(
                              onTap: hasAssignments
                                  ? () => setDialogState(() => selectedId = id)
                                  : null,
                              enabled: hasAssignments,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: isSelected
                                    ? AppShellTokens.emerald2
                                    : AppShellTokens.textMuted(isDark),
                              ),
                              title: Text(
                                name,
                                style: AppShellTokens.inter(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppShellTokens.textPrimary(isDark),
                                ),
                              ),
                              subtitle: Text(
                                hasAssignments
                                    ? '$count Salesperson assignment${count == 1 ? '' : 's'}'
                                    : 'No Salesperson assigned',
                                style: AppShellTokens.inter(
                                  fontSize: 11.5,
                                  color: AppShellTokens.textMuted(isDark),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  if (selectedId != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Salesperson assignments of $targetCampaignName will be replaced with those of $selectedName. Telecaller settings are not changed.',
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        color: const Color(0xFFB45309),
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    selectedId == null ? null : () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppShellTokens.emerald,
                ),
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || selectedId == null || !mounted) return;
    await _copySalesAllocationFrom(
      selectedId!,
      targetCampaignId,
      targetCampaignName,
    );
  }

  Future<void> _copySalesAllocationFrom(
    String sourceCampaignId,
    String targetCampaignId,
    String targetCampaignName,
  ) async {
    final pendingKey = 'same_as_$targetCampaignId';
    setState(() => _pendingActionIds.add(pendingKey));
    try {
      List<Map<String, dynamic>> copied;
      if (widget.onCopyAlloc != null) {
        copied = await widget.onCopyAlloc!(sourceCampaignId, targetCampaignId);
      } else {
        final res = await DioClient.dio.post(
          ApiConstants.adminAllocationCategoryCopy,
          data: {
            'sourceCampaignId': sourceCampaignId,
            'targetCampaignId': targetCampaignId,
          },
        );
        final payload = res.data is Map ? res.data as Map : {};
        final data = payload['data'] is Map ? payload['data'] as Map : {};
        copied = (data['allocations'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      if (!mounted) return;
      final target = targetCampaignId.trim().toUpperCase();
      setState(() {
        _categoryAllocations.removeWhere(
          (a) =>
              (a['role'] ?? '').toString().toUpperCase() == 'SALES' &&
              (a['campaign_id'] ?? '').toString().toUpperCase() == target,
        );
        _categoryAllocations.addAll(copied);
        _pendingActionIds.remove(pendingKey);
      });
      _showToast(
        'Copied allocation to $targetCampaignName',
        tone: _ToastTone.success,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _pendingActionIds.remove(pendingKey));
      var message = 'Failed to copy Salesperson allocation.';
      if (e is DioException) {
        final body = e.response?.data;
        if (body is Map &&
            (body['message']?.toString().trim().isNotEmpty ?? false)) {
          message = body['message'].toString();
        }
      }
      _showToast(message, tone: _ToastTone.error);
    }
  }

  Future<void> _toggleSalespersonAvailability(
    String userId,
    String userName,
    bool newStatus,
  ) async {
    if (_pendingActionIds.contains(userId)) return;

    final index =
        _salespersons.indexWhere((u) => u['id']?.toString() == userId);
    if (index == -1) return;

    final oldAllocEnabled =
        _salespersons[index]['isAllocatedEnabled'] != false &&
            _salespersons[index]['status'] != 'INACTIVE';
    final Map<String, bool> oldCategoryStates = {};
    for (final alloc in _categoryAllocations) {
      if (alloc['user_id']?.toString() == userId && alloc['id'] != null) {
        oldCategoryStates[alloc['id'].toString()] =
            alloc['is_enabled'] != false;
      }
    }

    setState(() {
      _salespersons[index]['isAllocatedEnabled'] = newStatus;
      final currentStatus = _salespersons[index]['status']?.toString();
      if (currentStatus != 'LOGGED_OUT') {
        _salespersons[index]['status'] = newStatus ? 'ACTIVE' : 'INACTIVE';
      }
      for (final alloc in _categoryAllocations) {
        if (alloc['user_id']?.toString() == userId) {
          alloc['is_enabled'] = newStatus;
        }
      }
      _pendingActionIds.add(userId);
    });

    try {
      String? serverStatus;
      if (widget.onToggleUserAvail != null) {
        serverStatus = await widget.onToggleUserAvail!(userId, newStatus);
      } else {
        final response = await DioClient.dio.post(
          ApiConstants.adminAllocationConfigUserAvailability,
          data: {
            'userId': userId,
            'isEnabled': newStatus,
          },
        );
        serverStatus = response.data?['data']?['status']?.toString();
      }

      if (!mounted) return;
      setState(() {
        _pendingActionIds.remove(userId);
        if (serverStatus != null && serverStatus.isNotEmpty) {
          _salespersons[index]['status'] = serverStatus;
        }
      });
      _showToast(
        newStatus
            ? '$userName is available'
            : '$userName is paused everywhere',
        tone: newStatus ? _ToastTone.success : _ToastTone.warning,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _salespersons[index]['isAllocatedEnabled'] = oldAllocEnabled;
        _salespersons[index]['status'] = oldAllocEnabled ? 'ACTIVE' : 'INACTIVE';
        if (oldCategoryStates.isNotEmpty) {
          for (final alloc in _categoryAllocations) {
            final id = alloc['id']?.toString();
            if (id != null && oldCategoryStates.containsKey(id)) {
              alloc['is_enabled'] = oldCategoryStates[id];
            }
          }
        }
        _pendingActionIds.remove(userId);
      });
      _showToast(
        'Failed to update status for $userName: $e',
        tone: _ToastTone.error,
      );
    }
  }

  Future<void> _toggleCategoryAllocation(
    String allocationId,
    bool newStatus,
  ) async {
    if (_pendingActionIds.contains(allocationId)) return;

    final index = _categoryAllocations
        .indexWhere((a) => a['id']?.toString() == allocationId);
    if (index == -1) return;

    final oldStatus = _categoryAllocations[index]['is_enabled'] != false;
    setState(() {
      _categoryAllocations[index]['is_enabled'] = newStatus;
      _pendingActionIds.add(allocationId);
    });

    try {
      if (widget.onToggleAlloc != null) {
        await widget.onToggleAlloc!(allocationId, newStatus);
      } else {
        await DioClient.dio.patch(
          ApiConstants.adminAllocationCategoryToggle(allocationId),
          data: {'isEnabled': newStatus},
        );
      }
      if (!mounted) return;
      setState(() {
        _pendingActionIds.remove(allocationId);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _categoryAllocations[index]['is_enabled'] = oldStatus;
        _pendingActionIds.remove(allocationId);
      });
      _showToast('Failed to update toggle: $e', tone: _ToastTone.error);
    }
  }

  Future<void> _deleteCategoryAllocation(
    String allocationId,
    String userName,
  ) async {
    if (_pendingActionIds.contains(allocationId)) return;

    final index = _categoryAllocations
        .indexWhere((a) => a['id']?.toString() == allocationId);
    if (index == -1) return;

    final removedItem = _categoryAllocations[index];

    setState(() {
      _categoryAllocations.removeAt(index);
      _pendingActionIds.add(allocationId);
    });

    try {
      if (widget.onDeleteAlloc != null) {
        await widget.onDeleteAlloc!(allocationId);
      } else {
        await DioClient.dio.delete(
          ApiConstants.adminAllocationCategoryDelete(allocationId),
        );
      }
      if (!mounted) return;
      setState(() {
        _pendingActionIds.remove(allocationId);
      });
      _showToast('$userName removed', tone: _ToastTone.neutral);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _categoryAllocations.insert(index, removedItem);
        _pendingActionIds.remove(allocationId);
      });
      _showToast('Failed to remove assignment: $e', tone: _ToastTone.error);
    }
  }

  void _openQuickAssign({
    required GlobalKey anchorKey,
    required String role,
    required String campaignId,
    required String categoryName,
    required String campaignTitle,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final availableUsers = role == 'Sales' ? _salespersons : _telecallers;
    final assigned = _getAssignedAllocations(role, campaignId, categoryName);
    final assignedUserIds =
        assigned.map((a) => a['user_id']?.toString() ?? '').toSet();

    if (screenWidth >= 520 && anchorKey.currentContext != null) {
      LcQuickAssignPopover.show(
        context: context,
        anchorKey: anchorKey,
        headerLabel: role == 'Sales' ? 'ADD SALESPERSON' : 'ASSIGN TELECALLER',
        poolUsers: availableUsers,
        assignedUserIds: assignedUserIds,
        isTelecaller: role == 'Telecaller',
        onSelectUser: (u) => _assignUserToCategory(
          role: role,
          campaignId: campaignId,
          categoryName: categoryName,
          user: u,
        ),
      );
      return;
    }

    _openQuickAssignModal(
      role: role,
      campaignId: campaignId,
      categoryName: categoryName,
      campaignTitle: campaignTitle,
    );
  }

  void _openQuickAssignModal({
    required String role,
    required String campaignId,
    required String categoryName,
    required String campaignTitle,
  }) {
    final availableUsers = role == 'Sales' ? _salespersons : _telecallers;
    final assigned = _getAssignedAllocations(role, campaignId, categoryName);
    final assignedUserIds = assigned.map((a) => a['user_id']?.toString()).toSet();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final accent = role == 'Sales'
            ? const Color(0xFF10B981)
            : const Color(0xFF2563EB);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            role == 'Sales'
                                ? 'Assign Salesperson'
                                : 'Assign Telecaller',
                            style: AppShellTokens.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            role == 'Sales'
                                ? '$campaignTitle · $categoryName'
                                : campaignTitle,
                            style: AppShellTokens.inter(
                              fontSize: 12.5,
                              color: AppShellTokens.textMuted(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: AppShellTokens.border(isDark)),
                const SizedBox(height: 10),
                if (availableUsers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        role == 'Sales'
                            ? 'No salespersons found.'
                            : 'No telecallers found.',
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          color: AppShellTokens.textMuted(isDark),
                        ),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: availableUsers.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: AppShellTokens.border(isDark),
                      ),
                      itemBuilder: (context, i) {
                        final u = availableUsers[i];
                        final uId = u['id']?.toString() ?? '';
                        final uName = u['name']?.toString() ?? 'Unnamed';
                        final isAlready = assignedUserIds.contains(uId);
                        final avColor = lcAvatarColor(
                          uName,
                          isTelecaller: role == 'Telecaller',
                        );

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            radius: 17,
                            backgroundColor: avColor,
                            child: Text(
                              lcInitials(uName),
                              style: AppShellTokens.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          title: Text(
                            uName,
                            style: AppShellTokens.inter(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          subtitle: Text(
                            'Workload: ${u['currentWorkload'] ?? 0} leads',
                            style: AppShellTokens.inter(
                              fontSize: 12,
                              color: AppShellTokens.textMuted(isDark),
                            ),
                          ),
                          trailing: isAlready
                              ? const LcBadge(
                                  label: 'Assigned',
                                  tone: LcBadgeTone.gray,
                                )
                              : ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    _assignUserToCategory(
                                      role: role,
                                      campaignId: campaignId,
                                      categoryName: categoryName,
                                      user: u,
                                    );
                                  },
                                  child: Text(
                                    'Assign',
                                    style: AppShellTokens.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isPoolUserAvailable(String userId) {
    for (final u in _salespersons) {
      if (u['id']?.toString() == userId) {
        return u['isAllocatedEnabled'] != false;
      }
    }
    return true;
  }

  bool _isPoolUserAccountActive(String userId, bool isTelecaller) {
    final pool = isTelecaller ? _telecallers : _salespersons;
    for (final u in pool) {
      if (u['id']?.toString() == userId) {
        return u['isActive'] != false;
      }
    }
    return true;
  }

  ({int total, int gaps}) _computeBoardStats(bool isSalesView) {
    int total = 0;
    int gaps = 0;
    for (final camp in _campaigns) {
      final campId = (camp['id'] ?? '').toString();
      if (isSalesView) {
        for (final cat in _salesPropertyCategories) {
          final list = _getAssignedAllocations('Sales', campId, cat['name']);
          total += list.length;
          final hasLive = list.any((a) {
            final uid = a['user_id']?.toString() ?? '';
            return a['is_enabled'] != false && _isPoolUserAvailable(uid);
          });
          if (!hasLive) gaps++;
        }
      } else {
        final list = _getAssignedAllocations('Telecaller', campId, 'ALL');
        total += list.length;
        final hasLive = list.any((a) => a['is_enabled'] != false);
        if (!hasLive) gaps++;
      }
    }
    return (total: total, gaps: gaps);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;

    final bool isOff = _targetRole == 'NONE';
    final bool isSalesView =
        isOff ? _manualPlanningSalesView : _targetRole == 'Sales';

    final canvasBg = isDark ? const Color(0xFF0D1426) : const Color(0xFFFFFFFF);
    final hPad = isMobile ? 16.0 : 24.0;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape):
            LcQuickAssignPopover.dismiss,
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          backgroundColor: canvasBg,
          body: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: AppShellTokens.emerald,
                  ),
                )
              : _errorMessage != null
                  ? _buildErrorView(isDark)
                  : RefreshIndicator(
                      onRefresh: _loadConfig,
                      child: CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                hPad,
                                isMobile ? 14 : 20,
                                hPad,
                                0,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildHeader(isDark, isMobile),
                                  const SizedBox(height: 18),
                                  _buildDualRoleTogglesCard(isDark, isMobile),
                                  const SizedBox(height: 18),
                                  if (isOff) ...[
                                    LcManualPlanningBanner(
                                      isSalesView: _manualPlanningSalesView,
                                      onSelectView: (sales) {
                                        LcQuickAssignPopover.dismiss();
                                        setState(
                                          () => _manualPlanningSalesView = sales,
                                        );
                                      },
                                      onEnableSelectedMode: () =>
                                          _handleToggleRole(
                                        _manualPlanningSalesView
                                            ? 'Sales'
                                            : 'Telecaller',
                                      ),
                                      isDark: isDark,
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                  _buildSectionHeader(
                                    isSalesView: isSalesView,
                                    isDark: isDark,
                                    isMobile: isMobile,
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ),
                            ),
                          ),
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _StickyPoolHeaderDelegate(
                              isDark: isDark,
                              isMobile: isMobile,
                              canvasBg: canvasBg,
                              height: isMobile ? 118.0 : 124.0,
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 200),
                                opacity: isOff ? 0.72 : 1.0,
                                child: _buildUserDraggablePool(
                                  users: isSalesView
                                      ? _salespersons
                                      : _telecallers,
                                  role: isSalesView ? 'Sales' : 'Telecaller',
                                  isDark: isDark,
                                  accentColor: isSalesView
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF2563EB),
                                ),
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                hPad,
                                isMobile ? 12 : 16,
                                hPad,
                                48,
                              ),
                              child: AnimatedOpacity(
                                duration: const Duration(milliseconds: 200),
                                opacity: isOff ? 0.74 : 1.0,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildSearchField(isDark),
                                    const SizedBox(height: 16),
                                    if (isSalesView)
                                      _buildSalespersonCampaignsList(
                                        isDark,
                                        isOff: isOff,
                                      )
                                    else
                                      _buildTelecallerCampaignsList(
                                        isDark,
                                        isOff: isOff,
                                      ),
                                  ],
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

  Widget _buildHeader(bool isDark, bool isMobile) {
    final busy = _pendingActionIds.isNotEmpty || _isUpdatingRole;

    final left = Row(
      children: [
        LcBackButton(
          isDark: isDark,
          onTap: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/admin/lead-allocation');
            }
          },
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Lead Allocation Configuration',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: isMobile ? 20 : 25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: AppShellTokens.textPrimary(isDark),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Dynamic campaign & property-category lead routing',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final right = Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        LcSaveStatusPill(isBusy: busy, isDark: isDark),
        LcButton(
          label: 'Refresh',
          icon: Icons.refresh_rounded,
          onTap: _loadConfig,
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          left,
          const SizedBox(height: 12),
          right,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        right,
      ],
    );
  }

  Widget _buildErrorView(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red.shade400),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? 'An error occurred',
              textAlign: TextAlign.center,
              style: AppShellTokens.inter(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 16),
            LcButton(
              label: 'Try Again',
              icon: Icons.refresh_rounded,
              primary: true,
              onTap: _loadConfig,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDualRoleTogglesCard(bool isDark, bool isMobile) {
    final bool isTelecallerOn = _targetRole == 'Telecaller';
    final bool isSalespersonOn = _targetRole == 'Sales';
    final bool isBothOff = _targetRole == 'NONE';

    late Color noteBg;
    late Color noteBorder;
    late Color noteText;
    late String noteBody;
    late String noteActionLabel;
    late VoidCallback noteAction;

    if (isSalespersonOn) {
      noteBg = isDark ? const Color(0xFF0E2B22) : const Color(0xFFF0FDF4);
      noteBorder =
          isDark ? const Color(0xFF1F6B4F) : const Color(0xFFBBF7D0);
      noteText = isDark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);
      noteBody =
          'Salesperson mode is ON. Leads route directly to salespersons by campaign and property category (Residential, Commercial, Land & Plot, Industrial).';
      noteActionLabel = 'View dashboard';
      noteAction = () => context.go('/dashboard');
    } else if (isTelecallerOn) {
      noteBg = isDark ? const Color(0xFF112042) : const Color(0xFFEFF6FF);
      noteBorder =
          isDark ? const Color(0xFF1E40AF) : const Color(0xFFBFDBFE);
      noteText = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
      noteBody =
          'Telecaller mode is ON. Incoming campaign leads route to assigned telecallers in round-robin order. The dashboard shows both telecaller and sales data.';
      noteActionLabel = 'View dashboard';
      noteAction = () => context.go('/dashboard');
    } else {
      noteBg = isDark ? const Color(0xFF2B210B) : const Color(0xFFFFFBEB);
      noteBorder =
          isDark ? const Color(0xFF92400E) : const Color(0xFFFDE68A);
      noteText = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
      noteBody =
          'Routing is OFF. New campaign leads wait in the allocation queue. You can still drag & drop or assign people below to plan the allocation.';
      noteActionLabel = 'Open queue';
      noteAction = () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/admin/lead-allocation');
        }
      };
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 20,
        vertical: isMobile ? 16 : 18,
      ),
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF221F45)
                      : const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.alt_route_rounded,
                  color: isDark
                      ? const Color(0xFFA78BFA)
                      : const Color(0xFF7C3AED),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lead Allocation Routing Mode',
                      style: AppShellTokens.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Turn on Telecaller or Salesperson routing. Only one can be on at a time, or both can be off.',
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              if (_isUpdatingRole) ...[
                const SizedBox(width: 10),
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCol = constraints.maxWidth >= 780;
              final teleCard = LcRoutingOptionCard(
                title: 'Telecaller',
                subtitle: 'Campaign leads route to telecallers first',
                flowSteps: const ['Campaign', 'Telecaller', 'Sales'],
                icon: Icons.headset_mic_outlined,
                isOn: isTelecallerOn,
                activeColor: const Color(0xFF2563EB),
                lightTintBg: const Color(0xFFEFF6FF),
                lightTintBorder: const Color(0xFFBFDBFE),
                isDark: isDark,
                onToggle: () => _handleToggleRole('Telecaller'),
              );

              final salesCard = LcRoutingOptionCard(
                title: 'Salesperson',
                subtitle: 'Direct allocation to sales by property category',
                flowSteps: const ['Campaign', 'Category', 'Salesperson'],
                icon: Icons.work_outline_rounded,
                isOn: isSalespersonOn,
                activeColor: const Color(0xFF10B981),
                lightTintBg: const Color(0xFFECFDF5),
                lightTintBorder: const Color(0xFFA7F3D0),
                isDark: isDark,
                onToggle: () => _handleToggleRole('Sales'),
              );

              if (!twoCol) {
                return Column(
                  children: [
                    teleCard,
                    const SizedBox(height: 12),
                    salesCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: teleCard),
                  const SizedBox(width: 14),
                  Expanded(child: salesCard),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: noteBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: noteBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  isBothOff
                      ? Icons.pause_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                  color: noteText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        noteBody,
                        style: AppShellTokens.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: noteText,
                        ),
                      ),
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: noteAction,
                          child: Text(
                            noteActionLabel,
                            style: AppShellTokens.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: noteText,
                            ).copyWith(
                              decoration: TextDecoration.underline,
                              decorationColor: noteText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isBothOff) ...[
                  const SizedBox(width: 12),
                  InkWell(
                    onTap: _openQueue,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Text(
                        'Open queue',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required bool isSalesView,
    required bool isDark,
    required bool isMobile,
  }) {
    final poolLen = isSalesView ? _salespersons.length : _telecallers.length;
    final stats = _computeBoardStats(isSalesView);
    final gapNoun = isSalesView
        ? (stats.gaps == 1 ? 'category' : 'categories')
        : (stats.gaps == 1 ? 'campaign' : 'campaigns');

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isSalesView
              ? 'Salesperson Campaign Lead Allocation'
              : 'Telecaller Campaign Lead Allocation',
          style: AppShellTokens.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppShellTokens.textPrimary(isDark),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          isSalesView
              ? 'Drag salespersons into property categories below, or click + on any category.'
              : 'Drag telecallers into campaign connections. Leads route to assigned telecallers.',
          style: AppShellTokens.inter(
            fontSize: 12.5,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
      ],
    );

    final kpis = Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        LcBadge(
          label: '$poolLen ${isSalesView ? 'Salespersons' : 'Telecallers'}',
          tone: isSalesView ? LcBadgeTone.green : LcBadgeTone.blue,
        ),
        LcBadge(
          label: '${stats.total} assignments',
          tone: LcBadgeTone.line,
        ),
        if (stats.gaps > 0)
          LcBadge(
            label: '⚠ ${stats.gaps} $gapNoun without anyone',
            tone: LcBadgeTone.amber,
          )
        else if (_campaigns.isNotEmpty)
          const LcBadge(
            label: '✓ Full coverage',
            tone: LcBadgeTone.green,
          ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 10),
          kpis,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        kpis,
      ],
    );
  }

  Widget _buildUserDraggablePool({
    required List<Map<String, dynamic>> users,
    required String role,
    required bool isDark,
    required Color accentColor,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final scrollCtrl = isMobile
        ? (role == 'Sales'
            ? _mobileSalesPoolScrollController
            : _mobileTelecallerPoolScrollController)
        : (role == 'Sales'
            ? _salesPoolScrollController
            : _telecallerPoolScrollController);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 16,
        vertical: isMobile ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.pan_tool_outlined, size: 16, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        role == 'Sales'
                            ? 'Available Salespersons'
                            : 'Available Telecallers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                    ),
                    if (!isMobile) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          role == 'Sales'
                              ? 'Hold & drag into any drop zone below · switch someone off to pause all their leads'
                              : 'Hold & drag into any drop zone below',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppShellTokens.inter(
                            fontSize: 11.5,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _PoolScrollBtn(
                icon: Icons.chevron_left_rounded,
                isDark: isDark,
                onTap: () {
                  if (scrollCtrl.hasClients) {
                    scrollCtrl.animateTo(
                      (scrollCtrl.offset - 220)
                          .clamp(0.0, scrollCtrl.position.maxScrollExtent),
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
              ),
              const SizedBox(width: 4),
              _PoolScrollBtn(
                icon: Icons.chevron_right_rounded,
                isDark: isDark,
                onTap: () {
                  if (scrollCtrl.hasClients) {
                    scrollCtrl.animateTo(
                      (scrollCtrl.offset + 220)
                          .clamp(0.0, scrollCtrl.position.maxScrollExtent),
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (users.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No active users found for this role.',
                style: AppShellTokens.inter(
                  fontSize: 12,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
            )
          else
            SizedBox(
              height: 48,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: false,
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                  },
                ),
                child: SingleChildScrollView(
                  controller: scrollCtrl,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: users.map((u) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _buildDraggableUserChip(
                          u,
                          role,
                          isDark,
                          accentColor,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDraggableUserChip(
    Map<String, dynamic> user,
    String role,
    bool isDark,
    Color accentColor,
  ) {
    final userId = user['id']?.toString() ?? '';
    final name = user['name']?.toString() ?? 'User';
    final workload = (user['currentWorkload'] as num?)?.toInt() ?? 0;
    final isAllocEnabled = user['isAllocatedEnabled'] != false;
    final isAccountActive = user['isActive'] != false;
    final isPending = _pendingActionIds.contains(userId);
    final canDrag = !isPending;

    final chipContent = _PoolUserChip(
      name: name,
      workload: workload,
      isDark: isDark,
      accentColor: accentColor,
      isSales: role == 'Sales',
      isAllocEnabled: isAllocEnabled,
      isAccountActive: isAccountActive,
      isPending: isPending,
      onToggleAvail: (val) =>
          _toggleSalespersonAvailability(userId, name, val),
    );

    if (!canDrag) return chipContent;

    return Draggable<Map<String, dynamic>>(
      data: user,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.drag_indicator, color: Colors.white, size: 15),
              const SizedBox(width: 6),
              Text(
                name,
                style: AppShellTokens.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: chipContent),
      child: chipContent,
    );
  }

  Widget _buildSearchField(bool isDark) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 46,
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _searchFocused
              ? AppShellTokens.emerald2
              : AppShellTokens.border(isDark),
        ),
        boxShadow: _searchFocused
            ? [
                BoxShadow(
                  color: AppShellTokens.emerald2.withValues(alpha: 0.14),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        onChanged: (val) => setState(() => _searchQuery = val),
        style: AppShellTokens.inter(
          fontSize: 13.5,
          color: AppShellTokens.textPrimary(isDark),
        ),
        decoration: InputDecoration(
          hintText: 'Search campaigns or connections…',
          hintStyle: AppShellTokens.inter(
            fontSize: 13.5,
            color: AppShellTokens.textMuted(isDark),
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: AppShellTokens.textMuted(isDark),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildSalespersonCampaignsList(bool isDark, {required bool isOff}) {
    final filteredCampaigns = _campaigns.where((c) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final name = (c['name'] ?? '').toString().toLowerCase();
      final id = (c['id'] ?? '').toString().toLowerCase();
      final provider = (c['provider'] ?? '').toString().toLowerCase();
      return name.contains(q) || id.contains(q) || provider.contains(q);
    }).toList();

    if (filteredCampaigns.isEmpty) {
      return _buildEmptyCampaignState(isDark);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth;
        final bool isTwoCol = maxWidth >= 900;
        const double spacing = 16.0;
        final double cardWidth =
            isTwoCol ? (maxWidth - spacing) / 2 : maxWidth;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: filteredCampaigns.map((camp) {
            return SizedBox(
              width: cardWidth,
              child: _buildSalespersonCampaignCard(camp, isDark, isOff: isOff),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildTelecallerCampaignsList(bool isDark, {required bool isOff}) {
    final filteredCampaigns = _campaigns.where((c) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final name = (c['name'] ?? '').toString().toLowerCase();
      final id = (c['id'] ?? '').toString().toLowerCase();
      final provider = (c['provider'] ?? '').toString().toLowerCase();
      return name.contains(q) || id.contains(q) || provider.contains(q);
    }).toList();

    if (filteredCampaigns.isEmpty) {
      return _buildEmptyCampaignState(isDark);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth;
        final bool isTwoCol = maxWidth >= 900;
        const double spacing = 16.0;
        final double cardWidth =
            isTwoCol ? (maxWidth - spacing) / 2 : maxWidth;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: filteredCampaigns.map((camp) {
            return SizedBox(
              width: cardWidth,
              child: _buildTelecallerCampaignConnectionCard(
                camp,
                isDark,
                isOff: isOff,
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildEmptyCampaignState(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Center(
        child: Text(
          _searchQuery.isNotEmpty
              ? 'No campaigns match "$_searchQuery".'
              : 'No campaigns found in database.',
          style: AppShellTokens.inter(
            fontSize: 13.5,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
      ),
    );
  }

  ({Color bg, Color fg}) _campaignIconPalette(
    String campName,
    String provider,
    bool isDark,
  ) {
    final key = '$campName $provider'.toLowerCase();
    if (key.contains('housing')) {
      return (
        bg: isDark ? AppShellTokens.emeraldBgDark : const Color(0xFFECFDF5),
        fg: isDark ? AppShellTokens.emeraldLightText : const Color(0xFF047857),
      );
    }
    if (key.contains('meta') || key.contains('facebook')) {
      return (
        bg: isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF),
        fg: isDark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB),
      );
    }
    return (
      bg: isDark ? const Color(0xFF221F45) : const Color(0xFFF5F3FF),
      fg: isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED),
    );
  }

  Widget _buildSalespersonCampaignCard(
    Map<String, dynamic> campaign,
    bool isDark, {
    required bool isOff,
  }) {
    final campId = (campaign['id'] ?? '').toString();
    final campName = campaign['name']?.toString() ?? campId;
    final provider = campaign['provider']?.toString() ?? '';
    final isConnection = campaign['isConnection'] == true;

    int totalAssigned = 0;
    int coveredCategories = 0;
    for (final cat in _salesPropertyCategories) {
      final list = _getAssignedAllocations('Sales', campId, cat['name']);
      totalAssigned += list.length;
      final hasLive = list.any((a) {
        final uid = a['user_id']?.toString() ?? '';
        return a['is_enabled'] != false && _isPoolUserAvailable(uid);
      });
      if (hasLive) coveredCategories++;
    }

    final iconColors = _campaignIconPalette(campName, provider, isDark);

    return Container(
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 430;
                final titleGroup = Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconColors.bg,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.campaign_outlined,
                        size: 20,
                        color: iconColors.fg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            campName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (isConnection)
                                const LcBadge(
                                  label: 'CONNECTION',
                                  tone: LcBadgeTone.blue,
                                  height: 18,
                                  fontSize: 10,
                                  uppercaseMono: true,
                                ),
                              Text(
                                provider.isNotEmpty
                                    ? 'Source: $provider'
                                    : 'Marketing Campaign',
                                style: AppShellTokens.inter(
                                  fontSize: 11.5,
                                  color: AppShellTokens.textMuted(isDark),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                final rightGroup = Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    LcBadge(
                      label: totalAssigned > 0
                          ? '$totalAssigned assigned'
                          : 'Unassigned',
                      tone: totalAssigned > 0
                          ? LcBadgeTone.green
                          : LcBadgeTone.gray,
                    ),
                    Tooltip(
                      message:
                          'Copy Salesperson allocation from another campaign',
                      child: LcButton(
                        label: 'Same As',
                        icon: Icons.copy_all_rounded,
                        small: true,
                        isBusy: _pendingActionIds.contains('same_as_$campId'),
                        onTap: _pendingActionIds.contains('same_as_$campId')
                            ? null
                            : () => _showSameAsDialog(campId, campName),
                      ),
                    ),
                  ],
                );

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleGroup,
                      const SizedBox(height: 10),
                      rightGroup,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: titleGroup),
                    const SizedBox(width: 8),
                    rightGroup,
                  ],
                );
              },
            ),
          ),
          Divider(height: 1, color: AppShellTokens.border(isDark)),
          const SizedBox(height: 10),
          // 4-category coverage progress bar (.lc-cov)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Tooltip(
              message: '$coveredCategories of 4 categories covered',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  height: 4,
                  width: double.infinity,
                  color: AppShellTokens.softBg(isDark),
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: coveredCategories / 4.0,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 460;
                const spacing = 12.0;
                if (!isWide) {
                  return Column(
                    children: _salesPropertyCategories.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildSalesCategoryDropZone(
                          campaignId: campId,
                          campaignTitle: campName,
                          category: cat,
                          isDark: isDark,
                          isOff: isOff,
                        ),
                      );
                    }).toList(),
                  );
                }

                final colWidth = (constraints.maxWidth - spacing) / 2;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: _salesPropertyCategories.map((cat) {
                    return SizedBox(
                      width: colWidth,
                      child: _buildSalesCategoryDropZone(
                        campaignId: campId,
                        campaignTitle: campName,
                        category: cat,
                        isDark: isDark,
                        isOff: isOff,
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSalesCategoryDropZone({
    required String campaignId,
    required String campaignTitle,
    required Map<String, dynamic> category,
    required bool isDark,
    required bool isOff,
  }) {
    final catName = category['name'] as String;
    final catIcon = category['icon'] as IconData;
    final catColor = category['color'] as Color;
    final assigned = _getAssignedAllocations('Sales', campaignId, catName);
    final addBtnKey = _anchorKeyFor('Sales|$campaignId|$catName');

    return DragTarget<Map<String, dynamic>>(
      onWillAcceptWithDetails: (details) =>
          details.data['isAllocatedEnabled'] != false,
      onAcceptWithDetails: (details) => _assignUserToCategory(
        role: 'Sales',
        campaignId: campaignId,
        categoryName: catName,
        user: details.data,
      ),
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        final zoneBg = isHovered
            ? AppShellTokens.surface(isDark)
            : (isDark ? const Color(0xFF0F1629) : const Color(0xFFF9FAFB));
        final zoneBorder =
            isHovered ? catColor : AppShellTokens.border(isDark);

        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 112),
          decoration: BoxDecoration(
            color: zoneBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: zoneBorder,
              width: isHovered ? 1.5 : 1.0,
            ),
            boxShadow: isHovered
                ? [
                    BoxShadow(
                      color: catColor.withValues(alpha: 0.16),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
                child: Row(
                  children: [
                    Icon(catIcon, size: 16, color: catColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              catName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppShellTokens.textPrimary(isDark),
                              ),
                            ),
                          ),
                          if (assigned.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              '${assigned.length}',
                              style: AppShellTokens.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppShellTokens.textMuted(isDark),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    _ZoneAddButton(
                      key: addBtnKey,
                      color: catColor,
                      isDark: isDark,
                      tooltip: 'Add salesperson to $catName',
                      onTap: () => _openQuickAssign(
                        anchorKey: addBtnKey,
                        role: 'Sales',
                        campaignId: campaignId,
                        categoryName: catName,
                        campaignTitle: campaignTitle,
                      ),
                    ),
                  ],
                ),
              ),
              if (assigned.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: LcDashedContainer(
                    borderColor: isHovered
                        ? catColor
                        : (isDark
                            ? AppShellTokens.darkPopoverBorder
                            : const Color(0xFFD1D5DB)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isHovered ? 'Drop here' : 'No one assigned',
                          style: AppShellTokens.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isHovered
                                ? catColor
                                : (isDark
                                    ? const Color(0xFFFCD34D)
                                    : const Color(0xFFB45309)),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isHovered
                              ? 'Release to assign to $catName'
                              : 'Leads will wait in the queue · drop a salesperson here',
                          textAlign: TextAlign.center,
                          style: AppShellTokens.inter(
                            fontSize: 11,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                _ScrollableAssignedUserList(
                  assigned: assigned,
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  itemBuilder: (alloc) => _buildAssignedUserTile(
                    allocation: alloc,
                    isDark: isDark,
                    isTelecaller: false,
                    isOff: isOff,
                    accentColor: const Color(0xFF10B981),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTelecallerCampaignConnectionCard(
    Map<String, dynamic> campaign,
    bool isDark, {
    required bool isOff,
  }) {
    final campId = (campaign['id'] ?? '').toString();
    final campName = campaign['name']?.toString() ?? campId;
    final provider = campaign['provider']?.toString() ?? '';
    final isConnection = campaign['isConnection'] == true;
    final assigned = _getAssignedAllocations('Telecaller', campId, 'ALL');
    final assignBtnKey = _anchorKeyFor('Telecaller|$campId|ALL');
    final iconColors = _campaignIconPalette(campName, provider, isDark);

    return DragTarget<Map<String, dynamic>>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => _assignUserToCategory(
        role: 'Telecaller',
        campaignId: campId,
        categoryName: 'ALL',
        user: details.data,
      ),
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: AppShellTokens.surface(isDark),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isHovered
                  ? const Color(0xFF2563EB)
                  : AppShellTokens.border(isDark),
              width: isHovered ? 1.5 : 1.0,
            ),
            boxShadow: isHovered
                ? [
                    BoxShadow(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.14),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 430;
                    final titleGroup = Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: iconColors.bg,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.campaign_outlined,
                            size: 20,
                            color: iconColors.fg,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                campName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppShellTokens.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppShellTokens.textPrimary(isDark),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (isConnection)
                                    const LcBadge(
                                      label: 'CONNECTION',
                                      tone: LcBadgeTone.blue,
                                      height: 18,
                                      fontSize: 10,
                                      uppercaseMono: true,
                                    ),
                                  Text(
                                    provider.isNotEmpty
                                        ? 'Provider: $provider'
                                        : 'Marketing Campaign Connection',
                                    style: AppShellTokens.inter(
                                      fontSize: 11.5,
                                      color: AppShellTokens.textMuted(isDark),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                    final rightGroup = Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        LcBadge(
                          label:
                              '${assigned.length} telecaller${assigned.length == 1 ? '' : 's'}',
                          tone: LcBadgeTone.blue,
                        ),
                        SizedBox(
                          key: assignBtnKey,
                          child: LcButton(
                            label: 'Assign',
                            icon: Icons.add_rounded,
                            small: true,
                            foregroundColor: isDark
                                ? const Color(0xFF93C5FD)
                                : const Color(0xFF2563EB),
                            onTap: () => _openQuickAssign(
                              anchorKey: assignBtnKey,
                              role: 'Telecaller',
                              campaignId: campId,
                              categoryName: 'ALL',
                              campaignTitle: campName,
                            ),
                          ),
                        ),
                      ],
                    );

                    if (narrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleGroup,
                          const SizedBox(height: 10),
                          rightGroup,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: titleGroup),
                        const SizedBox(width: 8),
                        rightGroup,
                      ],
                    );
                  },
                ),
              ),
              Divider(height: 1, color: AppShellTokens.border(isDark)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 130),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0F1629)
                        : const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isHovered
                          ? const Color(0xFF2563EB)
                          : AppShellTokens.border(isDark),
                      width: isHovered ? 1.5 : 1.0,
                    ),
                  ),
                  child: assigned.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(10),
                          child: LcDashedContainer(
                            borderColor: isHovered
                                ? const Color(0xFF2563EB)
                                : (isDark
                                    ? AppShellTokens.darkPopoverBorder
                                    : const Color(0xFFD1D5DB)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 28,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isHovered
                                      ? 'Drop Telecaller here'
                                      : 'No telecallers assigned',
                                  style: AppShellTokens.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isHovered
                                        ? const Color(0xFF2563EB)
                                        : (isDark
                                            ? const Color(0xFFFCD34D)
                                            : const Color(0xFFB45309)),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isHovered
                                      ? 'Release to assign to $campName'
                                      : 'Drag a telecaller here or click Assign',
                                  textAlign: TextAlign.center,
                                  style: AppShellTokens.inter(
                                    fontSize: 11.5,
                                    color: AppShellTokens.textMuted(isDark),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _ScrollableAssignedUserList(
                          assigned: assigned,
                          padding: const EdgeInsets.all(8),
                          itemBuilder: (alloc) => _buildAssignedUserTile(
                            allocation: alloc,
                            isDark: isDark,
                            isTelecaller: true,
                            isOff: isOff,
                            accentColor: const Color(0xFF2563EB),
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAssignedUserTile({
    required Map<String, dynamic> allocation,
    required bool isDark,
    required bool isTelecaller,
    required bool isOff,
    required Color accentColor,
  }) {
    final allocId = allocation['id']?.toString() ?? '';
    final userId = allocation['user_id']?.toString() ?? '';
    final userName = allocation['user_name']?.toString() ?? 'User';
    final bool isCategoryEnabled = allocation['is_enabled'] != false;
    final bool isAccountActive = _isPoolUserAccountActive(userId, isTelecaller);
    final bool isPoolAvail = isTelecaller || _isPoolUserAvailable(userId);
    final bool live = isCategoryEnabled && isPoolAvail && isAccountActive;
    final bool isPending = _pendingActionIds.contains(allocId);
    final avColor = live
        ? lcAvatarColor(userName, isTelecaller: isTelecaller)
        : (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1));

    final String statusText;
    final Color statusColor;
    if (!isAccountActive) {
      statusText = 'Account inactive in Employees';
      statusColor =
          isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
    } else if (live) {
      statusText =
          isOff ? 'Assigned · starts when routing is on' : 'Receiving leads';
      statusColor = isTelecaller
          ? (isDark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB))
          : (isDark ? const Color(0xFF34D399) : const Color(0xFF059669));
    } else if (!isPoolAvail) {
      statusText = 'Unavailable · off in pool';
      statusColor =
          isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
    } else {
      statusText = 'Paused for this category';
      statusColor =
          isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
    }

    return TweenAnimationBuilder<double>(
      key: ValueKey<String>(allocId),
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, -4 * (1 - t)),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: AppShellTokens.surface(isDark),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppShellTokens.border(isDark)),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: avColor,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                lcInitials(userName),
                style: AppShellTokens.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppShellTokens.textPrimary(isDark),
                    ),
                  ),
                  Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: 10.5,
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ),
            if (isPending)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                ),
              )
            else ...[
              LcToggleSwitch(
                value: isCategoryEnabled,
                activeColor: accentColor,
                isDark: isDark,
                scale: 0.85,
                semanticsLabel: 'Receive leads: $userName',
                onChanged: (val) => _toggleCategoryAllocation(allocId, val),
              ),
              const SizedBox(width: 4),
              _RowRemoveButton(
                isDark: isDark,
                tooltip: 'Remove $userName',
                onTap: () => _deleteCategoryAllocation(allocId, userName),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PoolScrollBtn extends StatelessWidget {
  final IconData icon;
  final bool isDark;
  final VoidCallback onTap;

  const _PoolScrollBtn({
    required this.icon,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: AppShellTokens.softBg(isDark),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 16,
            color: AppShellTokens.textSecondary(isDark),
          ),
        ),
      ),
    );
  }
}

class _PoolUserChip extends StatefulWidget {
  final String name;
  final int workload;
  final bool isDark;
  final Color accentColor;
  final bool isSales;
  final bool isAllocEnabled;
  final bool isAccountActive;
  final bool isPending;
  final ValueChanged<bool> onToggleAvail;

  const _PoolUserChip({
    required this.name,
    required this.workload,
    required this.isDark,
    required this.accentColor,
    required this.isSales,
    required this.isAllocEnabled,
    required this.isAccountActive,
    required this.isPending,
    required this.onToggleAvail,
  });

  @override
  State<_PoolUserChip> createState() => _PoolUserChipState();
}

class _PoolUserChipState extends State<_PoolUserChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final on = !widget.isSales || widget.isAllocEnabled;
    final avColor = on
        ? lcAvatarColor(widget.name, isTelecaller: !widget.isSales)
        : (widget.isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1));
    final borderColor = _hovered
        ? widget.accentColor.withValues(alpha: 0.65)
        : AppShellTokens.border(widget.isDark);
    final bg = on
        ? AppShellTokens.surface(widget.isDark)
        : (widget.isDark ? AppShellTokens.darkSoft : const Color(0xFFF9FAFB));

    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.fromLTRB(5, 4, 8, 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: widget.isDark ? 0.3 : 0.12,
                    ),
                    blurRadius: 12,
                    spreadRadius: -4,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: avColor,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                lcInitials(widget.name),
                style: AppShellTokens.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.name,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: on
                        ? AppShellTokens.textPrimary(widget.isDark)
                        : AppShellTokens.textMuted(widget.isDark),
                  ),
                ),
                Text(
                  widget.isAccountActive
                      ? (widget.isSales
                          ? '${widget.workload} allocated'
                          : '${widget.workload} leads')
                      : '${widget.workload} leads · Account inactive',
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    color: widget.isAccountActive
                        ? AppShellTokens.textMuted(widget.isDark)
                        : (widget.isDark
                            ? const Color(0xFFFCD34D)
                            : const Color(0xFFB45309)),
                  ),
                ),
              ],
            ),
            if (widget.isSales) ...[
              const SizedBox(width: 9),
              if (widget.isPending)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 1.8),
                )
              else
                Tooltip(
                  message: widget.isAllocEnabled
                      ? '${widget.name} available (click to pause)'
                      : '${widget.name} paused (click to enable)',
                  child: LcToggleSwitch(
                    value: widget.isAllocEnabled,
                    activeColor: widget.accentColor,
                    isDark: widget.isDark,
                    semanticsLabel: '${widget.name} available',
                    onChanged: widget.onToggleAvail,
                  ),
                ),
            ],
            const SizedBox(width: 6),
            Icon(
              Icons.drag_indicator_rounded,
              size: 14,
              color: widget.isDark
                  ? AppShellTokens.darkMuted
                  : AppShellTokens.lightMuted2,
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneAddButton extends StatefulWidget {
  final Color color;
  final bool isDark;
  final String tooltip;
  final VoidCallback onTap;

  const _ZoneAddButton({
    super.key,
    required this.color,
    required this.isDark,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<_ZoneAddButton> createState() => _ZoneAddButtonState();
}

class _ZoneAddButtonState extends State<_ZoneAddButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: _hovered
                  ? AppShellTokens.surface(widget.isDark)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.add_circle_outline_rounded,
              size: 17,
              color: widget.color,
            ),
          ),
        ),
      ),
    );
  }
}

class _RowRemoveButton extends StatefulWidget {
  final bool isDark;
  final String tooltip;
  final VoidCallback onTap;

  const _RowRemoveButton({
    required this.isDark,
    required this.tooltip,
    required this.onTap,
  });

  @override
  State<_RowRemoveButton> createState() => _RowRemoveButtonState();
}

class _RowRemoveButtonState extends State<_RowRemoveButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hovered
        ? (widget.isDark ? AppShellTokens.dangerBgDark : const Color(0xFFFEF2F2))
        : Colors.transparent;
    final fg = _hovered
        ? (widget.isDark
            ? AppShellTokens.dangerLightText
            : const Color(0xFFDC2626))
        : AppShellTokens.textMuted(widget.isDark);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Icon(Icons.close_rounded, size: 15, color: fg),
          ),
        ),
      ),
    );
  }
}

class _ScrollableAssignedUserList extends StatefulWidget {
  final List<Map<String, dynamic>> assigned;
  final Widget Function(Map<String, dynamic> alloc) itemBuilder;
  final EdgeInsetsGeometry padding;

  const _ScrollableAssignedUserList({
    required this.assigned,
    required this.itemBuilder,
    this.padding = const EdgeInsets.all(8),
  });

  @override
  State<_ScrollableAssignedUserList> createState() =>
      _ScrollableAssignedUserListState();
}

class _ScrollableAssignedUserListState
    extends State<_ScrollableAssignedUserList> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.assigned.length <= 4) {
      return Padding(
        padding: widget.padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: widget.assigned.map(widget.itemBuilder).toList(),
        ),
      );
    }

    return Padding(
      padding: widget.padding,
      child: SizedBox(
        height: 206,
        child: Scrollbar(
          controller: _scrollController,
          thumbVisibility: true,
          radius: const Radius.circular(4),
          thickness: 4,
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.only(right: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: widget.assigned.map(widget.itemBuilder).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

class _StickyPoolHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  final bool isDark;
  final bool isMobile;
  final Color canvasBg;

  _StickyPoolHeaderDelegate({
    required this.child,
    required this.height,
    required this.isDark,
    required this.canvasBg,
    this.isMobile = false,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final isPinned = shrinkOffset > 2.0;
    return SizedBox.expand(
      child: Container(
        color: canvasBg,
        padding: EdgeInsets.fromLTRB(
          isMobile ? 16 : 24,
          4,
          isMobile ? 16 : 24,
          4,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: isPinned
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyPoolHeaderDelegate oldDelegate) => true;
}
