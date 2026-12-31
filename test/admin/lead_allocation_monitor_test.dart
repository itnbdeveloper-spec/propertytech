import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/security/role_guard.dart';
import 'package:propkart/features/admin/bloc/lead_allocation_monitor_bloc.dart';
import 'package:propkart/features/admin/widgets/lead_allocation_config_widgets.dart';
import 'package:propkart/features/admin/widgets/lead_allocation_monitor_widgets.dart';
import 'package:propkart/features/auth/models/user_model.dart';

class _TestMonitorBloc
    extends Bloc<LeadAllocationMonitorEvent, LeadAllocationMonitorState>
    implements LeadAllocationMonitorBloc {
  final List<LeadAllocationMonitorEvent> events = [];

  _TestMonitorBloc(Map<String, dynamic> initialData)
      : super(LeadAllocationMonitorState(loading: false, data: initialData)) {
    on<LeadAllocationMonitorEvent>((event, emit) {
      events.add(event);
      if (event is ToggleAllocationEngineRequested) {
        final next = Map<String, dynamic>.from(state.data);
        next['engineEnabled'] = event.enabled;
        emit(
          LeadAllocationMonitorState(
            loading: false,
            data: next,
            info: event.enabled
                ? 'Allocation Engine is on'
                : 'Allocation Engine paused',
          ),
        );
      } else if (event is RecoverStaleLeadsRequested) {
        emit(
          LeadAllocationMonitorState(
            loading: false,
            data: state.data,
            info: 'Recovered 2 stale leads back to queue.',
          ),
        );
      } else if (event is AllocateOldLeadsRequested) {
        emit(
          LeadAllocationMonitorState(
            loading: false,
            data: state.data,
            info: 'Successfully allocated 4 old untouched leads.',
          ),
        );
      } else if (event is LeadReassignRequested) {
        emit(
          LeadAllocationMonitorState(
            loading: false,
            data: state.data,
            info: 'Lead reassigned successfully.',
          ),
        );
      }
    });
  }
}

Map<String, dynamic> _sampleMonitorData({
  String targetRole = 'Sales',
  bool engineEnabled = true,
  bool balanced = false,
  int oldUntouched = 4,
  int historyCount = 7,
}) {
  final history = <Map<String, dynamic>>[
    for (var i = 0; i < historyCount; i++)
      {
        'id': 'hist-$i',
        'lead_id': 'lead-${100 + i}',
        'lead_name': 'Pooja Iyer ${i + 1}',
        'lead_phone': '980221322$i',
        'lead_campaign': i.isEven ? 'Housing Leads' : 'Meta Luxury',
        'lead_source': i.isEven ? 'Housing' : 'Meta Ads',
        'assignment_type': i == 0
            ? 'PEER_TRANSFER'
            : (i == 1 ? 'OLD_UNTOUCHED_ALLOCATION' : 'ASSIGNMENT'),
        'from_telecaller_id': i == 0 ? 'sp-1' : null,
        'from_telecaller_name': i == 0 ? 'Viral Jadeja' : null,
        'to_telecaller_id': 'sp-2',
        'to_telecaller_name': 'Rajan Purani',
        'assigned_at': '2026-12-09T10:20:3$i.000Z',
        'reason': i == 0 ? 'Workload balancing transfer' : null,
        'lead': {
          'id': 'lead-${100 + i}',
          'sanitized_phone': '980221322$i',
          'sanitized_email': 'pooja${i + 1}@example.com',
          'campaign_name': i.isEven ? 'Housing Leads' : 'Meta Luxury',
          'source': i.isEven ? 'Housing' : 'Meta Ads',
          'allocation_status': targetRole == 'Sales'
              ? 'ASSIGNED_TO_SALES'
              : 'ASSIGNED_TO_TELECALLER',
          'call_attempt_count': i + 2,
          'received_at': '2026-12-09T09:10:00Z',
          'is_old_untouched': i == 1,
          'raw_json': {
            'full_name': 'Pooja Iyer ${i + 1}',
            'preferred_budget': '85 Lakhs - 1.1 Cr',
            'property_type': '3 BHK Apartment',
            'preferred_location': 'Gota, Ahmedabad',
          },
        },
      },
  ];

  return {
    'targetRole': targetRole,
    'engineEnabled': engineEnabled,
    '_fetchedAt': DateTime.now().toIso8601String(),
    'tokenExpirationHours': 8,
    'queue': {
      'waitingLeads': 3,
      'waitingOver5Minutes': 1,
      'waitingOver15Minutes': 0,
      'waitingOver1Hour': 0,
      'longestWaitingMinutes': 7,
      'unallocatedOldUntouchedCount': oldUntouched,
    },
    'telecallers': [
      {
        'id': 'sp-1',
        'name': 'Viral Jadeja',
        'status': 'ACTIVE',
        'heartbeatFresh': true,
        'isManuallyOff': false,
        'currentWorkload': balanced ? 10 : 4,
        'maxCapacity': 50,
        'propertyListingCount': 3,
        'requirementCount': balanced ? 7 : 1,
        'totalAssigned': 12,
        'newLeads': 2,
        'cnr': 1,
        'callbacks': 1,
        'salesTransfers': 3,
        'remainingOffSeconds': 18000,
      },
      {
        'id': 'sp-2',
        'name': 'Rajan Purani',
        'status': 'ACTIVE',
        'heartbeatFresh': true,
        'isManuallyOff': false,
        'currentWorkload': balanced ? 12 : 19,
        'maxCapacity': 50,
        'propertyListingCount': 8,
        'requirementCount': 11,
        'totalAssigned': 28,
        'newLeads': 6,
        'cnr': 4,
        'callbacks': 9,
        'salesTransfers': 5,
        'remainingOffSeconds': 19500,
      },
      {
        'id': 'sp-3',
        'name': 'Rakesh Jadav',
        'status': 'LOGGED_OUT',
        'heartbeatFresh': false,
        'isManuallyOff': false,
        'currentWorkload': 39,
        'maxCapacity': 50,
        'propertyListingCount': 16,
        'requirementCount': 23,
        'totalAssigned': 45,
        'newLeads': 10,
        'cnr': 5,
        'callbacks': 4,
        'salesTransfers': 7,
        'remainingOffSeconds': 14000,
      },
      {
        'id': 'sp-4',
        'name': 'Somel Rathod',
        'status': 'ACTIVE',
        'heartbeatFresh': true,
        'isManuallyOff': false,
        'currentWorkload': balanced ? 11 : 1,
        'maxCapacity': 50,
        'propertyListingCount': 1,
        'requirementCount': 0,
        'totalAssigned': 6,
        'newLeads': 1,
        'cnr': 0,
        'callbacks': 0,
        'salesTransfers': 2,
        'remainingOffSeconds': 21600,
      },
    ],
    'recentAssignments': history,
  };
}

Widget _wrapTestApp(
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return MaterialApp(
    themeMode: themeMode,
    theme: ThemeData.light(useMaterial3: true),
    darkTheme: ThemeData.dark(useMaterial3: true),
    home: Scaffold(body: child),
  );
}

void _setScreenSize(WidgetTester tester, double w, double h) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(w, h);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    RoleGuard.currentUser = const UserModel(
      id: 'admin-1',
      email: 'admin@propkart.test',
      fullName: 'Propkart Admin',
      role: 'Admin',
      permissions: ['admin', 'users', 'properties', 'requirements', 'reports'],
      mfaEnabled: false,
    );
    // Warm up PermissionMatrixService outside FakeAsync zones so its background
    // polling timer does not trigger pending-timer failures inside testWidgets.
    RoleGuard.canAction('page.lead_allocation.configure');
  });

  testWidgets(
    'Desktop layout matches reference UI, keeps Recover Stale Leads & Old Untouched, and removes Session & Token Expiration',
    (tester) async {
      _setScreenSize(tester, 1400, 950);

      final bloc = _TestMonitorBloc(_sampleMonitorData());
      await tester.pumpWidget(
        _wrapTestApp(LeadAllocationMonitorScreen(bloc: bloc)),
      );
      await tester.pumpAndSettle();

      // Header + controls
      expect(find.text('Lead Allocation Monitoring'), findsOneWidget);
      expect(find.text('Allocation Engine: Active'), findsOneWidget);
      expect(find.text('Recover Stale Leads'), findsWidgets);
      expect(find.text('Configure'), findsOneWidget);

      // KPI strip (.la-k); queue latency chips strip removed
      expect(find.text('Auto-assign'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Leads waiting'), findsOneWidget);
      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.byType(LaQueueLatencyChip), findsNothing);
      expect(find.text('Waiting: '), findsNothing);
      expect(find.text('Old Untouched: '), findsNothing);

      // Old Untouched Leads Allocation kept intact
      expect(find.text('Old Untouched Leads Allocation'), findsOneWidget);
      expect(find.text('Allocate Leads'), findsWidgets);

      // Session & Token Expiration MUST NOT be present
      expect(find.text('Session & Token Expiration'), findsNothing);
      expect(find.text('Auto-Logout'), findsNothing);

      // Workload & Balance banner: all 4 cards render on 1 horizontal row on desktop
      expect(find.text('Sales Team Workload & Status (4)'), findsOneWidget);
      final memberCards = find.byType(LaWorkloadMemberCard);
      expect(memberCards, findsNWidgets(4));
      final firstCardY = tester.getTopLeft(memberCards.at(0)).dy;
      for (var i = 1; i < 4; i++) {
        expect(tester.getTopLeft(memberCards.at(i)).dy, firstCardY);
      }
      expect(find.byType(LaWorkloadTag), findsWidgets);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Recent Sales Assignments supports Show all toggle, View Details full info modal, and Reassign',
    (tester) async {
      _setScreenSize(tester, 1400, 950);

      final bloc = _TestMonitorBloc(_sampleMonitorData(historyCount: 7));
      await tester.pumpWidget(
        _wrapTestApp(LeadAllocationMonitorScreen(bloc: bloc)),
      );
      await tester.pumpAndSettle();

      // Initially capped at 5 rows matching lead-allocation.html
      expect(
        find.text('Recent Sales Assignments & Reassignments (7)'),
        findsOneWidget,
      );
      expect(find.byType(LaAssignmentRow), findsNWidgets(5));
      expect(find.text('Show all 7'), findsOneWidget);

      // Expand Show all
      await tester.ensureVisible(find.text('Show all 7'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show all 7'));
      await tester.pumpAndSettle();
      expect(find.byType(LaAssignmentRow), findsNWidgets(7));
      expect(find.text('Show less'), findsOneWidget);

      // Open View Details on first assignment
      final viewDetailsButtons = find.text('View Details');
      expect(viewDetailsButtons, findsNWidgets(7));
      await tester.ensureVisible(viewDetailsButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(viewDetailsButtons.first);
      await tester.pumpAndSettle();

      // Verify full lead details dialog contents
      expect(find.text('Lead ID: lead-100'), findsOneWidget);
      expect(find.text('Client & Contact Information'), findsOneWidget);
      expect(find.text('Assignment Details'), findsOneWidget);
      expect(find.text('Lead Form & Question Responses'), findsOneWidget);
      expect(find.text('pooja1@example.com'), findsOneWidget);
      expect(find.text('85 Lakhs - 1.1 Cr'), findsOneWidget);
      expect(find.text('3 BHK Apartment'), findsOneWidget);
      expect(find.text('Gota, Ahmedabad'), findsOneWidget);
      expect(find.text('Reassign Lead'), findsOneWidget);

      // Trigger Reassign from details modal
      await tester.tap(find.text('Reassign Lead'));
      await tester.pumpAndSettle();
      expect(find.text('Reassign Lead to Salesperson'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Reassign'));
      await tester.pumpAndSettle();

      expect(
        bloc.events.whereType<LeadReassignRequested>().length,
        1,
      );
    },
  );

  testWidgets(
    'Recover Stale Leads, Allocate Leads, and Engine off confirmation dispatch bloc events with toast feedback',
    (tester) async {
      _setScreenSize(tester, 1400, 950);

      final bloc = _TestMonitorBloc(_sampleMonitorData(oldUntouched: 4));
      await tester.pumpWidget(
        _wrapTestApp(LeadAllocationMonitorScreen(bloc: bloc)),
      );
      await tester.pumpAndSettle();

      // Recover Stale Leads action
      await tester.ensureVisible(find.text('Recover Stale Leads').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recover Stale Leads').first);
      await tester.pumpAndSettle();
      expect(find.text('Recover Stale Assigned Leads'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Run Recovery'));
      await tester.pumpAndSettle();
      expect(
        bloc.events.whereType<RecoverStaleLeadsRequested>().length,
        1,
      );
      expect(
        find.text('Recovered 2 stale leads back to queue.'),
        findsOneWidget,
      );

      // Allocate Old Untouched Leads action
      await tester.ensureVisible(find.text('Allocate Leads').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Allocate Leads').first);
      await tester.pumpAndSettle();
      expect(find.text('Allocate Old Untouched Leads'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Allocate Now'));
      await tester.pumpAndSettle();
      expect(
        bloc.events.whereType<AllocateOldLeadsRequested>().length,
        1,
      );

      // Scroll back to top before toggling Engine switch
      await tester.ensureVisible(find.byType(LcToggleSwitch).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LcToggleSwitch).first);
      await tester.pumpAndSettle();
      expect(find.text('Turn Allocation Engine off?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Turn off'));
      await tester.pumpAndSettle();

      final toggleEvents =
          bloc.events.whereType<ToggleAllocationEngineRequested>().toList();
      expect(toggleEvents.length, 1);
      expect(toggleEvents.first.enabled, isFalse);
      expect(find.text('Allocation Engine: Paused'), findsOneWidget);
    },
  );

  testWidgets(
    'Mobile 360px Dark Mode renders cleanly without overflow, retains core actions, and shows Telecaller timers',
    (tester) async {
      _setScreenSize(tester, 360, 780);

      final bloc = _TestMonitorBloc(
        _sampleMonitorData(targetRole: 'Telecaller', balanced: true),
      );
      await tester.pumpWidget(
        _wrapTestApp(
          LeadAllocationMonitorScreen(bloc: bloc),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lead Allocation Monitoring'), findsOneWidget);
      expect(find.text('Allocation Engine: Active'), findsOneWidget);
      expect(find.text('OFF-Time Counter'), findsWidgets);
      expect(find.text('24h Allowance Left'), findsWidgets);
      expect(find.text('Allocate Leads (4)'), findsOneWidget);
      expect(find.text('Session & Token Expiration'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Telecaller mode displays selected Telecallers from Configure with configured campaigns and inactive indicator',
    (tester) async {
      _setScreenSize(tester, 1400, 950);

      final data = {
        'targetRole': 'Telecaller',
        'engineEnabled': true,
        '_fetchedAt': DateTime.now().toIso8601String(),
        'queue': {
          'waitingLeads': 0,
          'waitingOver5Minutes': 0,
          'waitingOver15Minutes': 0,
          'waitingOver1Hour': 0,
          'longestWaitingMinutes': 0,
          'unallocatedOldUntouchedCount': 0,
        },
        'telecallers': [
          {
            'id': 'tc-1',
            'name': 'Prexa Vithalapara',
            'accountActive': false,
            'configuredCampaigns': ['META'],
            'isConfigEnabled': true,
            'status': 'BREAK',
            'heartbeatFresh': false,
            'isManuallyOff': false,
            'currentWorkload': 55,
            'maxCapacity': 300,
            'newLeads': 12,
            'cnr': 5,
            'callbacks': 3,
            'salesTransfers': 18,
            'remainingOffSeconds': 21600,
          },
          {
            'id': 'tc-2',
            'name': 'Zeel Mudaliyar',
            'accountActive': true,
            'configuredCampaigns': ['META', 'HOUSING'],
            'isConfigEnabled': true,
            'status': 'ACTIVE',
            'heartbeatFresh': true,
            'isManuallyOff': false,
            'currentWorkload': 105,
            'maxCapacity': 300,
            'newLeads': 40,
            'cnr': 10,
            'callbacks': 8,
            'salesTransfers': 24,
            'remainingOffSeconds': 21600,
          },
        ],
        'recentAssignments': [],
      };

      final bloc = _TestMonitorBloc(data);
      await tester.pumpWidget(
        _wrapTestApp(LeadAllocationMonitorScreen(bloc: bloc)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Telecallers Workload & Status (2)'), findsOneWidget);
      expect(find.text('Prexa Vithalapara'), findsOneWidget);
      expect(find.text('Zeel Mudaliyar'), findsOneWidget);
      expect(find.text('META'), findsNWidgets(2));
      expect(find.text('HOUSING'), findsOneWidget);
      expect(find.text('Account Inactive'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
