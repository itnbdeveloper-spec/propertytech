import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/features/admin/screens/lead_allocation_config_screen.dart';
import 'package:propkart/features/admin/widgets/lead_allocation_config_widgets.dart';

Map<String, dynamic> _sampleConfig({
  String targetRole = 'Sales',
}) =>
    {
      'targetRole': targetRole,
      'campaigns': [
        {
          'id': 'camp-meta',
          'name': 'Meta',
          'provider': 'META',
          'isConnection': true,
        },
        {
          'id': 'camp-housing',
          'name': 'Housing',
          'provider': 'HOUSING',
          'isConnection': true,
        },
      ],
      'telecallers': [
        {
          'id': 'tc-1',
          'name': 'Zeel Mudaliyar',
          'role': 'telecaller',
          'currentWorkload': 108,
        },
        {
          'id': 'tc-2',
          'name': 'Prexa Vithalapara',
          'role': 'telecaller',
          'currentWorkload': 55,
        },
      ],
      'salespersons': [
        {
          'id': 'sp-1',
          'name': 'Somel Rathod',
          'role': 'sales',
          'currentWorkload': 2,
          'status': 'ACTIVE',
          'isAllocatedEnabled': true,
        },
        {
          'id': 'sp-2',
          'name': 'Rajan Purani',
          'role': 'sales',
          'currentWorkload': 6,
          'status': 'ACTIVE',
          'isAllocatedEnabled': true,
        },
      ],
      'categoryAllocations': [
        {
          'id': 'alloc-1',
          'role': 'Sales',
          'campaign_id': 'camp-meta',
          'category_name': 'Residential',
          'user_id': 'sp-1',
          'user_name': 'Somel Rathod',
          'is_enabled': true,
        },
        {
          'id': 'alloc-2',
          'role': 'Telecaller',
          'campaign_id': 'camp-meta',
          'category_name': 'ALL',
          'user_id': 'tc-1',
          'user_name': 'Zeel Mudaliyar',
          'is_enabled': true,
        },
      ],
    };

Widget _wrapConfig({
  required Widget child,
  bool dark = false,
  double width = 1120,
}) {
  return MediaQuery(
    data: MediaQueryData(size: Size(width, 900)),
    child: MaterialApp(
      theme: dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
      home: SizedBox(width: width, height: 900, child: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LeadAllocationConfigScreen', () {
    testWidgets(
      'renders header, flow routing cards, pool chips, KPI badges, and campaign cards',
      (tester) async {
        tester.view.physicalSize = const Size(1180, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _wrapConfig(
            width: 1180,
            child: LeadAllocationConfigScreen(
              onFetchConfig: () async => _sampleConfig(targetRole: 'Sales'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Lead Allocation Configuration'), findsOneWidget);
        expect(find.text('All changes saved'), findsOneWidget);
        expect(find.text('Refresh'), findsOneWidget);

        // Routing mode cards + flow breadcrumb pills
        expect(find.text('Telecaller'), findsAtLeastNWidgets(1));
        expect(find.text('Salesperson'), findsAtLeastNWidgets(1));
        expect(find.text('Category'), findsOneWidget);
        expect(find.text('View dashboard'), findsOneWidget);

        // Section KPI badges
        expect(find.text('2 Salespersons'), findsOneWidget);
        expect(find.text('1 assignments'), findsOneWidget);
        expect(find.textContaining('without anyone'), findsOneWidget);

        // Campaigns & property categories
        expect(find.text('Meta'), findsOneWidget);
        expect(find.text('Housing'), findsOneWidget);
        final connBadgeSize = tester.getSize(
          find.ancestor(
            of: find.text('CONNECTION').first,
            matching: find.byType(LcBadge),
          ),
        );
        expect(connBadgeSize.width, lessThan(130));
        expect(find.text('Residential'), findsNWidgets(2));
        expect(find.text('Commercial'), findsNWidgets(2));
        expect(find.text('Land & Plot'), findsNWidgets(2));
        expect(find.text('Industrial'), findsNWidgets(2));
        expect(find.text('Receiving leads'), findsOneWidget);
      },
    );

    testWidgets(
      'toggles routing OFF to show live manual planning banner & view switcher, then switches to Telecaller',
      (tester) async {
        tester.view.physicalSize = const Size(1180, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final savedRoles = <String>[];

        await tester.pumpWidget(
          _wrapConfig(
            width: 1180,
            child: LeadAllocationConfigScreen(
              onFetchConfig: () async => _sampleConfig(targetRole: 'Sales'),
              onSetRole: (role) async {
                savedRoles.add(role);
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Turn OFF Salesperson routing
        await tester.tap(find.text('Direct allocation to sales by property category'));
        await tester.pumpAndSettle();

        expect(savedRoles, ['NONE']);
        expect(find.text('Routing is off · manual allocation'), findsOneWidget);
        expect(find.text('Open queue'), findsOneWidget);
        expect(find.text('Turn on Salesperson'), findsOneWidget);
        expect(find.text('Assigned · starts when routing is on'), findsOneWidget);

        // Switch manual planning view to Telecaller while still OFF
        await tester.tap(
          find.descendant(
            of: find.byType(LcManualPlanningBanner),
            matching: find.text('Telecaller'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Turn on Telecaller'), findsOneWidget);
        expect(find.text('Telecaller Campaign Lead Allocation'), findsOneWidget);

        // Turn on Telecaller directly from manual banner button
        await tester.tap(find.text('Turn on Telecaller'));
        await tester.pumpAndSettle();

        expect(savedRoles, ['NONE', 'Telecaller']);
        expect(find.text('Turn on Telecaller'), findsNothing);
        expect(find.text('2 Telecallers'), findsOneWidget);
      },
    );

    testWidgets(
      'opens animated + quick-assign popover, assigns user, toggles pause, and removes user with floating toast',
      (tester) async {
        tester.view.physicalSize = const Size(1180, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        String? toggledId;
        bool? toggledVal;
        String? deletedId;

        await tester.pumpWidget(
          _wrapConfig(
            width: 1180,
            child: LeadAllocationConfigScreen(
              onFetchConfig: () async => _sampleConfig(targetRole: 'Sales'),
              onAssignUser: (payload) async => {
                'id': 'alloc-new',
                'role': payload['role'],
                'campaign_id': payload['campaignId'],
                'category_name': payload['categoryName'],
                'user_id': payload['userId'],
                'is_enabled': true,
              },
              onToggleAlloc: (id, val) async {
                toggledId = id;
                toggledVal = val;
              },
              onDeleteAlloc: (id) async {
                deletedId = id;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap first '+' button (Meta -> Residential) to open .lc-pick animated popover
        await tester.tap(find.byIcon(Icons.add_circle_outline_rounded).first);
        await tester.pumpAndSettle();

        expect(find.text('ADD SALESPERSON'), findsOneWidget);
        // Only unassigned salesperson (Rajan Purani) is listed inside picker
        expect(find.text('Rajan Purani'), findsNWidgets(2)); // 1 in pool + 1 in picker

        // Tap Rajan Purani inside the picker overlay
        await tester.tap(find.text('Rajan Purani').last);
        await tester.pumpAndSettle();

        expect(find.text('Rajan Purani assigned'), findsOneWidget);
        expect(find.text('2 assignments'), findsOneWidget);

        // Toggle pause on Somel Rathod row
        final toggleFinder = find.bySemanticsLabel('Receive leads: Somel Rathod');
        await tester.ensureVisible(toggleFinder);
        await tester.pumpAndSettle();
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(toggledId, 'alloc-1');
        expect(toggledVal, isFalse);
        expect(find.text('Paused for this category'), findsOneWidget);

        // Remove Somel Rathod row
        await tester.tap(find.byTooltip('Remove Somel Rathod'));
        await tester.pumpAndSettle();

        expect(deletedId, 'alloc-1');
        expect(find.text('Somel Rathod removed'), findsOneWidget);
      },
    );

    testWidgets(
      'search filter narrows campaigns and dark mobile 360px has zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          _wrapConfig(
            width: 360,
            dark: true,
            child: LeadAllocationConfigScreen(
              onFetchConfig: () async => _sampleConfig(targetRole: 'Sales'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final verticalScroll = find.byType(Scrollable).first;
        final searchFinder =
            find.widgetWithText(TextField, 'Search campaigns or connections…');
        await tester.scrollUntilVisible(
          searchFinder,
          180,
          scrollable: verticalScroll,
        );
        await tester.pumpAndSettle();

        expect(find.text('Meta'), findsOneWidget);

        await tester.enterText(searchFinder, 'Housing');
        await tester.pumpAndSettle();

        final housingFinder = find.text('Housing').last;
        await tester.scrollUntilVisible(
          housingFinder,
          180,
          scrollable: verticalScroll,
        );
        await tester.pumpAndSettle();

        expect(housingFinder, findsOneWidget);
        expect(find.text('Meta'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
