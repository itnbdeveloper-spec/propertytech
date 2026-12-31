import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/features/auth/bloc/auth_bloc.dart';
import 'package:propkart/features/auth/models/user_model.dart';
import 'package:propkart/features/properties/models/property_model.dart';
import 'package:propkart/features/properties/screens/recycle_bin_screen.dart';
import 'package:propkart/features/properties/widgets/recycle_bin/recycle_bin_widgets.dart';
import 'package:propkart/features/requirements/models/requirement_model.dart';

class _StubAuthBloc extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _StubAuthBloc()
      : super(
          const Authenticated(
            user: UserModel(
              id: 'admin-1',
              email: 'admin@nbdeveloper.com',
              role: 'Admin',
              permissions: [
                'page.recycle_bin',
                'page.recycle_bin.auto_delete',
                'page.recycle_bin.empty_bin',
                'page.recycle_bin.properties_restore',
                'page.recycle_bin.properties_delete',
                'page.recycle_bin.requirements_restore',
                'page.recycle_bin.requirements_delete',
              ],
              fullName: 'Propkart Admin',
            ),
          ),
        ) {
    on<AuthEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<PropertyModel> _sampleProperties() => [
      PropertyModel.fromJson({
        'id': 'prop-1',
        'property_code': 'PR-1248',
        'title': '504, Popular Paradise, Gota',
        'category_id': 'cat-1',
        'category_name': 'Residential',
        'property_type_id': 'pt-1',
        'property_type_name': 'Apartment',
        'listing_type_id': 'lt-rent',
        'listing_type': {'name': 'Rent'},
        'listing_type_name': 'Rent',
        'property_status_id': 'ps-1',
        'property_status_name': 'Available',
        'owner_name': 'G Singh',
        'owner_mobile': '9999900001',
        'price': 25000,
        'area_id': 'ar-1',
        'area_name': 'Gota',
        'city_id': 'ct-1',
        'city_name': 'Ahmedabad',
        'address': 'Gota',
        'created_by': 'u-1',
        'created_by_name': 'Prexa Vithalapara',
        'remarks': 'Rented out elsewhere',
        'created_at': DateTime.now().subtract(const Duration(days: 4)).toIso8601String(),
      }),
      PropertyModel.fromJson({
        'id': 'prop-2',
        'property_code': 'PS-0412',
        'title': '3 BHK, Applewoods Sorrel, South Bopal',
        'category_id': 'cat-1',
        'category_name': 'Residential',
        'property_type_id': 'pt-1',
        'property_type_name': 'Apartment',
        'listing_type_id': 'lt-resale',
        'listing_type': {'name': 'Re-sale'},
        'listing_type_name': 'Re-sale',
        'property_status_id': 'ps-1',
        'property_status_name': 'Available',
        'owner_name': 'Darshan Modi',
        'owner_mobile': '9999900002',
        'price': 8200000,
        'area_id': 'ar-2',
        'area_name': 'South Bopal',
        'city_id': 'ct-1',
        'city_name': 'Ahmedabad',
        'address': 'South Bopal',
        'created_by': 'u-2',
        'created_by_name': 'Rajan Purani',
        'remarks': 'Sold',
        'created_at': DateTime.now().subtract(const Duration(days: 26)).toIso8601String(),
      }),
    ];

List<RequirementModel> _sampleRequirements() => [
      RequirementModel.fromJson({
        'id': 'REQ-R-377210',
        'client_name': 'Kunal Desai',
        'client_mobile': '9999900003',
        'category_id': 'cat-1',
        'category_name': 'Residential',
        'property_type_id': 'pt-1',
        'property_type_name': '2 BHK',
        'configurationName': '2 BHK',
        'listingTypeId': 'lt-rent',
        'listing_type': {'name': 'Rent'},
        'listingTypeName': 'Rent',
        'area_names': ['Gota'],
        'minBudget': 15000,
        'maxBudget': 20000,
        'lead_source': 'Meta',
        'creatorName': 'Rajan Purani',
        'rejection_remark': 'Duplicate lead',
        'status': 'Active',
        'created_at': DateTime.now().subtract(const Duration(days: 8)).toIso8601String(),
      }),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget wrap(Widget child, {bool dark = false}) {
    return BlocProvider<AuthBloc>.value(
      value: _StubAuthBloc(),
      child: MaterialApp(
        theme: dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true),
        home: child,
      ),
    );
  }

  testWidgets(
    'matches recycle-bin.html desktop layout, animations, restore, bulk bar, and empty bin',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final restoredIds = <String>[];
      var emptiedCount = 0;

      await tester.pumpWidget(
        wrap(
          RecycleBinScreen(
            overrideBinProperties: _sampleProperties(),
            overrideBinRequirements: _sampleRequirements(),
            overrideAutoDeleteDays: 30,
            canAction: (_) => true,
            onRestoreProperty: (id) async => restoredIds.add(id),
            onEmptyBin: (_) async => emptiedCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      // Header, banner, uppercase side headers, and Rent property visible
      expect(find.text('Recycle Bin'), findsOneWidget);
      expect(find.text('Empty bin'), findsAtLeastNWidgets(1));
      expect(find.text('Restore anything within 30 days'), findsOneWidget);
      expect(find.text('RESTORED THIS SESSION'), findsOneWidget);
      expect(find.text('BIN SETTINGS'), findsOneWidget);
      expect(find.text('IN THE BIN'), findsOneWidget);
      expect(find.text('504, Popular Paradise, Gota'), findsOneWidget);
      expect(find.text('3 BHK, Applewoods Sorrel, South Bopal'), findsNothing);
      expect(find.text('₹25,000'), findsOneWidget);

      // Geometry check: row badges sit inline horizontally, not stacked full-width
      final codeRect = tester.getRect(find.widgetWithText(RbBadge, 'PR-1248'));
      final typeRect = tester.getRect(find.widgetWithText(RbBadge, 'RENT'));
      final delRect = tester.getRect(find.widgetWithText(RbBadge, 'Deleted'));
      expect((codeRect.center.dy - typeRect.center.dy).abs(), lessThan(2.0));
      expect((typeRect.center.dy - delRect.center.dy).abs(), lessThan(2.0));
      expect(codeRect.width, lessThan(140.0));
      expect(typeRect.width, lessThan(120.0));

      // Geometry check: pagination buttons sit inline on the right of the pager row
      final rowsPerPageRect = tester.getRect(find.text('Rows per page'));
      final prevRect = tester.getRect(find.text('‹ Prev'));
      final nextRect = tester.getRect(find.text('Next ›'));
      final page1Rect = tester
          .elementList(find.text('1'))
          .map((e) => (e.renderObject! as RenderBox).localToGlobal(Offset.zero) &
              (e.renderObject! as RenderBox).size)
          .firstWhere((r) => (r.center.dy - prevRect.center.dy).abs() < 2.0);
      expect((prevRect.center.dy - rowsPerPageRect.center.dy).abs(), lessThan(12.0));
      expect((page1Rect.center.dy - nextRect.center.dy).abs(), lessThan(2.0));
      expect(page1Rect.width, lessThan(80.0));
      expect(prevRect.left, greaterThan(rowsPerPageRect.right));
      expect(page1Rect.left, greaterThan(prevRect.right));
      expect(nextRect.left, greaterThan(page1Rect.right));

      // Filter chip switch: Re-sale -> shows Re-sale property
      await tester.tap(find.text('Re-sale'));
      await tester.pumpAndSettle();
      expect(find.text('3 BHK, Applewoods Sorrel, South Bopal'), findsOneWidget);
      expect(find.text('504, Popular Paradise, Gota'), findsNothing);

      // Switch back to Rent and restore PR-1248
      await tester.tap(find.text('Rent'));
      await tester.pumpAndSettle();
      expect(find.text('504, Popular Paradise, Gota'), findsOneWidget);

      await tester.tap(find.text('Restore').first);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(restoredIds, ['prop-1']);
      expect(find.text('504, Popular Paradise, Gota'), findsNothing);
      expect(find.text('1 item'), findsOneWidget);
      expect(find.text('Nothing here'), findsOneWidget);

      // Switch to Leads kind segment -> reveals lead kind cards & REQ-R-377210 under Requirement leads
      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();
      expect(find.text('Property listing leads'), findsOneWidget);
      expect(find.text('Requirement leads'), findsOneWidget);

      await tester.tap(find.text('Requirement leads'));
      await tester.pumpAndSettle();
      expect(find.text('Kunal Desai'), findsOneWidget);
      expect(find.text('2 BHK · ₹15K–₹20K'), findsOneWidget);

      // Check item -> floating bulk bar appears
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      expect(find.byType(RbFloatingBulkBar), findsOneWidget);
      expect(find.text('item selected'), findsOneWidget);
      expect(find.text('Restore selected'), findsOneWidget);

      // Clear selection hides floating bulk bar cleanly
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      // Empty bin requires typing DELETE before confirming
      await tester.tap(find.text('Empty bin').first);
      await tester.pumpAndSettle();
      expect(find.text('Empty the whole bin?'), findsOneWidget);

      await tester.enterText(
        find.descendant(of: find.byType(Material), matching: find.byType(TextField).last),
        'DELETE',
      );
      await tester.pump();
      await tester.tap(find.text('Empty bin').last);
      await tester.pumpAndSettle();

      expect(emptiedCount, 1);
      expect(find.text('Kunal Desai'), findsNothing);
    },
  );

  testWidgets('renders cleanly in dark mode on narrow viewport without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrap(
        RecycleBinScreen(
          overrideBinProperties: _sampleProperties(),
          overrideBinRequirements: _sampleRequirements(),
          overrideAutoDeleteDays: 30,
          canAction: (_) => true,
        ),
        dark: true,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('504, Popular Paradise, Gota'), findsOneWidget);
  });

  testWidgets('displays requirementCode (REQ-R / REQ-RS) instead of raw truncated UUID for leads', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final uuidLead = RequirementModel.fromJson({
      'id': 'da0dd84f-61f3-4c9a-9f11-123456789abc',
      'client_name': 'Apurv Thakkar',
      'client_mobile': '9999900004',
      'category_id': 'cat-1',
      'category_name': 'Residential',
      'property_type_id': 'pt-1',
      'property_type_name': 'Apartment',
      'configurationName': '2 BHK',
      'listingTypeId': 'lt-rent',
      'listing_type': {'name': 'Rent'},
      'listingTypeName': 'Rent',
      'area_names': ['Nava Vadaj'],
      'minBudget': 15000,
      'maxBudget': 15000,
      'lead_source': 'HOUSING',
      'creatorName': 'Propkart Admin',
      'status': 'Active',
      'created_at': DateTime.now().toIso8601String(),
    });

    await tester.pumpWidget(
      wrap(
        RecycleBinScreen(
          overrideBinProperties: const [],
          overrideBinRequirements: [uuidLead],
          overrideAutoDeleteDays: 30,
          canAction: (_) => true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Leads'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Requirement leads'));
    await tester.pumpAndSettle();

    expect(find.text(uuidLead.requirementCode), findsOneWidget);
    expect(uuidLead.requirementCode, startsWith('REQ-R-'));
    expect(find.text('da0dd84f-61f'), findsNothing);
  });

  testWidgets('custom RbDropdown opens below trigger with animated menu and updates value', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      wrap(
        RecycleBinScreen(
          overrideBinProperties: _sampleProperties(),
          overrideBinRequirements: _sampleRequirements(),
          overrideAutoDeleteDays: 30,
          canAction: (_) => true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final triggerRect = tester.getRect(find.text('Auto-delete after'));
    await tester.tap(find.text('30 days'));
    await tester.pumpAndSettle();

    // Popover opens cleanly below the trigger (doesn't overlap "Auto-delete after")
    final opt15Rect = tester.getRect(find.text('15 days'));
    expect(opt15Rect.top, greaterThan(triggerRect.bottom));
    expect(find.text('60 days'), findsOneWidget);

    await tester.tap(find.text('60 days'));
    await tester.pumpAndSettle();

    expect(find.text('Restore anything within 60 days'), findsOneWidget);
    expect(find.text('Auto-delete after 60 days'), findsOneWidget);
  });
}
