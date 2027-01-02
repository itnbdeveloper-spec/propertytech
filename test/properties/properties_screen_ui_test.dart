import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/design_system/mobile/mobile.dart';
import 'package:propkart/core/security/permission_matrix_service.dart';
import 'package:propkart/core/security/role_guard.dart';
import 'package:propkart/core/theme/theme_manager.dart';
import 'package:propkart/core/design_system/widgets/drawers.dart';
import 'package:propkart/core/design_system/widgets/form/crm_image_picker.dart';
import 'package:propkart/core/storage/crm_draft_repository.dart';
import 'package:propkart/core/storage/model_mappers.dart';
import 'package:propkart/features/auth/bloc/auth_bloc.dart';
import 'package:propkart/features/auth/models/user_model.dart';
import 'package:propkart/features/properties/bloc/properties_bloc.dart';
import 'package:propkart/features/properties/models/property_model.dart';
import 'package:propkart/features/properties/screens/add_edit_property_screen.dart';
import 'package:propkart/features/properties/screens/properties_screen.dart';
import 'package:propkart/features/properties/services/property_notes_controller.dart';
import 'package:propkart/features/properties/services/property_sharing_controller.dart';
import 'package:propkart/features/properties/widgets/properties_ui/add_property_ui_widgets.dart';
import 'package:propkart/features/properties/widgets/properties_ui/properties_map_view.dart';
import 'package:propkart/features/properties/widgets/properties_ui/properties_share_dialog.dart';
import 'package:propkart/features/properties/widgets/properties_ui/properties_table_view.dart';
import 'package:propkart/features/properties/widgets/properties_ui/properties_widgets.dart';
import 'package:propkart/core/security/access_control_bloc.dart';
import 'package:propkart/features/users/bloc/users_bloc.dart';

class _TestAuthBloc extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _TestAuthBloc()
      : super(const Authenticated(
          user: UserModel(
            id: 'admin-1',
            email: 'admin@propkart.test',
            fullName: 'Test Admin',
            role: 'Admin',
            permissions: ['admin', 'properties'],
          ),
        )) {
    on<AuthEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestUsersBloc extends Bloc<UsersEvent, UsersState> implements UsersBloc {
  _TestUsersBloc() : super(UsersInitial()) {
    on<UsersEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAccessControlBloc
    extends Bloc<AccessControlEvent, AccessControlState>
    implements AccessControlBloc {
  _TestAccessControlBloc()
      : super(AccessControlLoaded(
          controls: const {'action.properties.create'},
          isSuperAdmin: false,
          role: 'Admin',
          updatedAt: DateTime(2026),
        )) {
    on<AccessControlEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestPropertiesBloc extends Bloc<PropertiesEvent, PropertiesState>
    implements PropertiesBloc {
  final Set<String> _bookmarks = <String>{};

  _TestPropertiesBloc(List<PropertyModel> items)
      : super(PropertiesLoaded(
          properties: items,
          metadata: PropertyMetadataModel(
            cities: [LookupItem(id: 'c1', name: 'Mumbai')],
            areas: [
              AreaLookup(id: 'a1', name: 'Powai', cityId: 'c1', pincode: '400076'),
              AreaLookup(id: 'a2', name: 'Bhadaj', cityId: 'c1', pincode: '380060'),
            ],
            categories: [
              LookupItem(id: 'cat1', name: 'Residential'),
              LookupItem(id: 'cat2', name: 'Commercial'),
              LookupItem(id: 'cat3', name: 'Land & Plot'),
              LookupItem(id: 'cat4', name: 'Industrial'),
            ],
            types: [
              LookupItem(id: 'pt1', name: 'Flat', categoryId: 'cat1'),
              LookupItem(id: 'pt2', name: 'Bungalow', categoryId: 'cat1'),
              LookupItem(id: 'pt3', name: 'Office', categoryId: 'cat2'),
              LookupItem(id: 'pt4', name: 'NA Plot', categoryId: 'cat3'),
              LookupItem(id: 'pt5', name: 'Warehouse', categoryId: 'cat4'),
            ],
            configurations: [
              LookupItem(id: 'cfg1', name: '2 BHK', categoryId: 'cat1'),
              LookupItem(id: 'cfg2', name: '3 BHK', categoryId: 'cat1'),
            ],
            listingTypes: [
              LookupItem(id: 'lt-rent', name: 'Rent'),
              LookupItem(id: 'lt-sale', name: 'Re-Sale'),
            ],
            statuses: [
              LookupItem(id: 's1', name: 'Available'),
              LookupItem(id: 's2', name: 'Rented Out'),
              LookupItem(id: 's3', name: 'To Be Available'),
              LookupItem(id: 's4', name: 'Sold Out'),
            ],
            furnishings: [
              LookupItem(id: 'f1', name: 'Fully Furnished'),
              LookupItem(id: 'f2', name: 'Semi Furnished'),
            ],
            facings: [
              LookupItem(id: 'fc1', name: 'East'),
              LookupItem(id: 'fc2', name: 'North'),
            ],
            ownerships: const [],
            brokerages: [LookupItem(id: 'b1', name: 'Confirmed with owner')],
            amenities: [LookupItem(id: 'am1', name: 'Lift')],
          ),
          bookmarkedIds: const {},
          activeTab: 'All',
        )) {
    on<PropertiesEvent>((event, emit) {});
    on<ToggleBookmarkEvent>((event, emit) {
      if (_bookmarks.contains(event.propertyId)) {
        _bookmarks.remove(event.propertyId);
      } else {
        _bookmarks.add(event.propertyId);
      }
      final curr = state;
      if (curr is PropertiesLoaded) {
        emit(curr.copyWith(bookmarkedIds: Set<String>.from(_bookmarks)));
      }
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PropertyModel _sampleProperty({
  required String id,
  required String code,
  required String title,
  String category = 'Residential',
  String listingType = 'Rent',
  String status = 'Available',
  double price = 55000,
  double? brokerage,
  bool isNegotiable = false,
  String? ownerEmail,
  String? keysWith,
  String? blockWing,
  String? flatNo,
  String? section,
  String? addressStreet1,
  String? addressStreet2,
  DateTime? createdAt,
  List<String> images = const [],
}) {
  return PropertyModel(
    id: id,
    propertyCode: code,
    title: title,
    categoryId: 'cat1',
    categoryName: category,
    propertyTypeId: 'pt1',
    propertyTypeName: 'Apartment',
    listingTypeId: listingType == 'Rent' ? 'lt-rent' : 'lt-sale',
    listingTypeName: listingType,
    propertyStatusId: status == 'Available' ? 's1' : 's2',
    propertyStatusName: status,
    cityId: 'c1',
    cityName: 'Mumbai',
    areaId: 'a1',
    areaName: 'Powai',
    pincode: '400076',
    address: 'Hiranandani Gardens',
    addressStreet1: addressStreet1,
    addressStreet2: addressStreet2,
    price: price,
    isNegotiable: isNegotiable,
    deposit: 150000,
    maintenance: 3000,
    brokerage: brokerage,
    bedrooms: 2,
    bathrooms: 2,
    balconies: 1,
    parking: 1,
    ownerName: 'Sunil Rao',
    ownerMobile: '9988776655',
    ownerEmail: ownerEmail,
    keysWith: keysWith,
    blockWing: blockWing,
    flatNo: flatNo,
    section: section,
    isVerified: true,
    createdBy: 'admin-1',
    createdByName: 'Test Admin',
    createdAt: createdAt ?? DateTime(2026, 12, 10, 12),
    images: images,
    amenities: const [],
    videos: const [],
  );
}

Widget _wrapApp(
  Widget child, {
  required PropertiesBloc propertiesBloc,
  ThemeMode themeMode = ThemeMode.light,
}) {
  final router = GoRouter(
    initialLocation: '/properties',
    routes: [
      GoRoute(
        path: '/properties',
        builder: (_, _) => child,
      ),
    ],
  );

  return MultiBlocProvider(
    providers: [
      BlocProvider<AuthBloc>.value(value: _TestAuthBloc()),
      BlocProvider<UsersBloc>.value(value: _TestUsersBloc()),
      BlocProvider<AccessControlBloc>.value(value: _TestAccessControlBloc()),
      BlocProvider<PropertiesBloc>.value(value: propertiesBloc),
    ],
    child: MaterialApp.router(
      themeMode: themeMode,
      theme: ThemeData.light(useMaterial3: true),
      darkTheme: ThemeData.dark(useMaterial3: true),
      routerConfig: router,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await PermissionMatrixService.instance.resetToDefaults();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    CRMDraftRepository().clearDraft('property');
    await PermissionMatrixService.instance.resetToDefaults();
    RoleGuard.currentUser = const UserModel(
      id: 'admin-1',
      email: 'admin@propkart.test',
      fullName: 'Test Admin',
      role: 'Admin',
      permissions: ['admin', 'properties'],
    );
    ThemeManager().setRentMode(true);
    if (ThemeManager().isDarkMode) {
      await ThemeManager().toggleTheme();
    }
  });

  testWidgets('Desktop renders Properties UI controls, filters, shortlist, table toggle & pager',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1250);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final bloc = _TestPropertiesBloc([
      _sampleProperty(
        id: 'p-1',
        code: 'PROP-101',
        title: 'Luxury 2BHK Apartment',
        status: 'Available',
        createdAt: DateTime(2026, 12, 10, 12, 0),
      ),
      _sampleProperty(
        id: 'p-2',
        code: 'PROP-102',
        title: 'Lakeview Studio Suite',
        status: 'Rented Out',
        price: 38000,
        createdAt: DateTime(2026, 12, 10, 11, 0),
      ),
    ]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(tester.takeException(), isNull);
    expect(find.byType(MobileScreenScaffold), findsNothing);
    expect(find.text('Properties'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Re-Sale'), findsOneWidget);
    expect(find.text('Add Property'), findsOneWidget);
    expect(find.text('All Listings'), findsOneWidget);
    expect(find.text('Shortlisted Properties'), findsOneWidget);
    expect(find.byType(PvStatTile), findsNWidgets(6));
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Property type'), findsOneWidget);
    expect(find.text('Residential'), findsWidgets);
    expect(find.text('Commercial'), findsOneWidget);
    expect(find.text('Showing everything'), findsOneWidget);

    // Floating bottom bulk selection bar appears when a property checkbox is toggled
    final cardCheckboxes = find.byType(Checkbox);
    expect(cardCheckboxes, findsWidgets);
    await tester.ensureVisible(cardCheckboxes.at(1));
    await tester.pumpAndSettle();
    await tester.tap(cardCheckboxes.at(1));
    await tester.pumpAndSettle();
    expect(find.byType(PvFloatingBulkBar), findsOneWidget);
    expect(find.text('property selected'), findsOneWidget);
    expect(find.text('Compare property'), findsOneWidget);
    expect(find.text('Move to bin'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.byType(PvFloatingBulkBar), findsNothing);
    await tester.scrollUntilVisible(
      find.text('PROP-101'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PROP-101'), findsOneWidget);
    expect(find.text('View Details'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byType(PvPagerBar),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(PvPagerBar), findsOneWidget);
    expect(find.text('Rows per page'), findsOneWidget);

    // Scroll back up to filters
    await tester.ensureVisible(find.text('Status').first);
    await tester.pumpAndSettle();

    // Animated Status dropdown opens and filters cleanly
    await tester.tap(find.text('Status').first);
    await tester.pumpAndSettle();
    final rentedOption = find.descendant(
      of: find.byType(CompositedTransformFollower),
      matching: find.text('Rented Out'),
    );
    expect(rentedOption, findsOneWidget);
    await tester.tap(rentedOption);
    await tester.pumpAndSettle();
    expect(find.text('Filters active'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('PROP-102'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PROP-102'), findsOneWidget);
    expect(find.text('PROP-101'), findsNothing);

    // Clear Filters restores all items
    await tester.ensureVisible(find.text('Clear Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Showing everything'), findsOneWidget);

    // Area multi-select dropdown opens with an inline Search field
    await tester.tap(find.text('All areas').first);
    await tester.pumpAndSettle();
    final areaSearch = find.descendant(
      of: find.byType(CompositedTransformFollower),
      matching: find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Search area...',
      ),
    );
    expect(areaSearch, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CompositedTransformFollower),
        matching: find.text('Bhadaj'),
      ),
      findsOneWidget,
    );
    await tester.enterText(areaSearch, 'Bhad');
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(CompositedTransformFollower),
        matching: find.text('Bhadaj'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(CompositedTransformFollower),
        matching: find.text('Powai'),
      ),
      findsNothing,
    );
    // Dismiss Area popover by tapping outside
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('PROP-101'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PROP-101'), findsOneWidget);

    // Shortlist heart toggles bookmark and displays toast
    await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.ensureVisible(find.text('Shortlisted Properties'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shortlisted Properties'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('PROP-101'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PROP-101'), findsOneWidget);
    expect(find.text('PROP-102'), findsNothing);

    // Reset back to All Listings & switch to Table view
    await tester.ensureVisible(find.text('All Listings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All Listings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Table'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Table'));
    await tester.pumpAndSettle();
    expect(find.byType(PvPropertiesTableView), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Map view and verify map pane + list selection drawer
    await tester.ensureVisible(find.text('Map'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(find.byType(PvPropertiesMapView), findsOneWidget);
    expect(find.text('Refresh pins'), findsOneWidget);
    expect(find.text('Fit all'), findsOneWidget);
    // BHK pills in map toolbar stay compact on one row (not stretched full width)
    final anyPillBox = tester.getSize(
      find.ancestor(of: find.text('Any'), matching: find.byType(PvCategoryPill)),
    );
    expect(anyPillBox.width, lessThan(120));
    await tester.tap(find.text('2 BHK in Powai').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Map view paginates left sidebar by 7 & highlights clicked pin',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1250);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final items = List.generate(
      9,
      (i) => _sampleProperty(
        id: 'p-${i + 1}',
        code: 'PROP-${101 + i}',
        title: 'Residence ${i + 1}',
        price: 20000 + i * 5000,
        createdAt: DateTime(2026, 12, 10, 12 - i),
      ),
    );
    final bloc = _TestPropertiesBloc(items);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();

    expect(find.byType(PvPropertiesMapView), findsOneWidget);
    // First page shows items 1-7 of 9
    expect(find.text('1-7 of 9'), findsOneWidget);
    expect(find.textContaining('Residence 1'), findsOneWidget);
    expect(find.textContaining('Residence 8'), findsNothing);

    // Tapping page 2 button in sidebar shows items 8-9 of 9
    await tester.tap(
      find.descendant(
        of: find.byType(PvPropertiesMapView),
        matching: find.text('2'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('8-9 of 9'), findsOneWidget);
    expect(find.textContaining('Residence 8'), findsOneWidget);

    // Go back to page 1, then tap price pin for item 9 (₹60k) on map -> jumps back to page 2 + opens right detail card
    await tester.tap(
      find.descendant(
        of: find.byType(PvPropertiesMapView),
        matching: find.text('1'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1-7 of 9'), findsOneWidget);

    await tester.tap(find.text('₹60k').first);
    await tester.pumpAndSettle();
    expect(find.text('8-9 of 9'), findsOneWidget);
    expect(find.textContaining('Residence 9 ·'), findsOneWidget);
    expect(find.textContaining('Residence 9,'), findsOneWidget);
    expect(find.textContaining('PROP-109 · Added'), findsOneWidget);
    expect(find.text('Built-up'), findsOneWidget);
    expect(find.text('Furnishing'), findsOneWidget);
    expect(find.text('Bedrooms'), findsOneWidget);
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('Find matching leads →'), findsOneWidget);
    expect(find.text('Call owner'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('View details'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile dark mode renders Properties without layout overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    if (!ThemeManager().isDarkMode) {
      await ThemeManager().toggleTheme();
    }

    final bloc = _TestPropertiesBloc([
      _sampleProperty(
        id: 'p-1',
        code: 'PROP-101',
        title: 'Luxury 2BHK Apartment',
      ),
    ]);

    await tester.pumpWidget(
      _wrapApp(
        const PropertiesScreen(),
        propertiesBloc: bloc,
        themeMode: ThemeMode.dark,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(tester.takeException(), isNull);
    expect(find.byType(MobileScreenScaffold), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Luxury 2BHK Apartment'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Luxury 2BHK Apartment'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Add Property form renders reference UI, sidebar preview & dynamic categories',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1250);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final bloc = _TestPropertiesBloc([
      _sampleProperty(id: 'p-1', code: 'PROP-101', title: 'Sakar Heights'),
    ]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pumpAndSettle();

    // Tap + Add Property in header
    await tester.tap(find.text('Add Property'));
    await tester.pumpAndSettle();

    expect(find.byType(AddEditPropertyScreen), findsOneWidget);
    expect(find.byType(NwHeader), findsOneWidget);
    expect(find.byType(NwStepBar), findsOneWidget);
    expect(find.byType(NwRightSidebar), findsOneWidget);
    expect(find.byType(NwBottomBar), findsOneWidget);
    expect(find.text('Add new property'), findsOneWidget);
    expect(find.text('Listing quality'), findsOneWidget);

    // Residential defaults show Residential types & Configuration/BHK chips
    expect(find.text('Flat'), findsWidgets);
    expect(find.text('Bungalow'), findsOneWidget);
    expect(find.text('2 BHK'), findsOneWidget);
    expect(find.text('NA Plot'), findsNothing);

    // Switching category to Commercial hides Residential types and shows Commercial types
    await tester.tap(find.text('Commercial'));
    await tester.pumpAndSettle();
    expect(find.text('Office'), findsWidgets);
    expect(find.text('Flat'), findsNothing);

    // Switching category to Land & Plot hides Configuration / BHK and shows Land types
    await tester.tap(find.text('Land & Plot'));
    await tester.pumpAndSettle();
    expect(find.text('NA Plot'), findsWidgets);
    expect(find.text('Configuration / BHK'), findsNothing);

    // Select a Property Type under Land & Plot and enter property name -> live preview updates
    await tester.tap(find.text('NA Plot').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Greenfield Industrial Plot',
    );
    await tester.pumpAndSettle();
    expect(find.text('Greenfield Industrial Plot'), findsWidgets);

    // Advance Step 1 -> Step 2 (Location) -> Step 3 (Price) and verify Land details/Legal/Utilities
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('City, area, address and directions'), findsOneWidget);

    // Fill Address Street 1 on Step 2
    final street1Field = find.widgetWithText(TextFormField, 'Plot / unit no., society, street');
    await tester.enterText(street1Field, 'Plot 42, SG Highway');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Pricing & sizing'), findsOneWidget);
    expect(find.text('Land details'), findsOneWidget);
    expect(find.text('Legal details'), findsNWidgets(2));
    expect(find.text('Utilities'), findsOneWidget);
    expect(find.text('Amenities'), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets('Edit Property opens full-page wizard matching Add Property UI',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1250);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final bloc = _TestPropertiesBloc([
      _sampleProperty(
        id: 'p-1',
        code: 'PROP-101',
        title: 'Sakar Heights',
        images: const ['https://example.com/1.jpg', 'https://example.com/2.jpg'],
      ),
    ]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.scrollUntilVisible(
      find.byIcon(Icons.edit_outlined).first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    }
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull);
    }

    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(AddEditPropertyScreen), findsOneWidget);
    expect(find.byType(NwRightSidebar), findsOneWidget);
    expect(find.text('Edit property · PROP-101'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    // Selecting Re-Sale includes 'To Be Available' and 'Sold Out'
    final resaleFinder = find.descendant(
      of: find.byType(AddEditPropertyScreen),
      matching: find.text('Re-Sale'),
    );
    await tester.ensureVisible(resaleFinder);
    await tester.pump();
    await tester.tap(resaleFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('To Be Available'), findsOneWidget);
    expect(find.text('Sold Out'), findsOneWidget);

    // Compact thumbnail gallery hides edit/cancel buttons until cursor hover
    await tester.scrollUntilVisible(
      find.text('COVER'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('COVER'), findsOneWidget);
    expect(find.text('Make cover'), findsOneWidget);

    final pickerFinder = find.byType(CRMImagePicker);
    final hiddenEditRowFinder = find.descendant(
      of: pickerFinder,
      matching: find.byWidgetPredicate(
        (w) => w is AnimatedOpacity && w.opacity == 0.0,
      ),
    );
    expect(hiddenEditRowFinder, findsNWidgets(2));

    // Hover first thumbnail -> its edit & cancel icons become visible (opacity 1.0)
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('COVER')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final visibleEditRowFinder = find.descendant(
      of: pickerFinder,
      matching: find.byWidgetPredicate(
        (w) => w is AnimatedOpacity && w.opacity == 1.0,
      ),
    );
    expect(visibleEditRowFinder, findsOneWidget);
    expect(hiddenEditRowFinder, findsOneWidget);

    await tester.ensureVisible(find.text('Make cover'));
    await tester.pump();
    await tester.tap(find.text('Make cover'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('COVER'), findsOneWidget);
    expect(find.text('Make cover'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('PropertyModel round-trips isNegotiable, brokerage, ownerEmail, and keysWith', () {
    final model = PropertyModel.fromJson({
      'id': 'prop-99',
      'property_code': 'PR-99',
      'title': 'Skyline Residence',
      'price': 65000,
      'is_negotiable': true,
      'brokerage': 32500,
      'owner_email': 'skyline@example.com',
      'keys_with': 'Office / CRM Team',
    });

    expect(model.isNegotiable, isTrue);
    expect(model.brokerage, 32500);
    expect(model.ownerEmail, 'skyline@example.com');
    expect(model.keysWith, 'Office / CRM Team');

    final json = model.toJson();
    expect(json['is_negotiable'], isTrue);
    expect(json['brokerage'], 32500);
    expect(json['owner_email'], 'skyline@example.com');
    expect(json['keys_with'], 'Office / CRM Team');
  });

  testWidgets(
      'Step 3 & Step 4 layout: Rent terms 4-col, Floor dropdown, Parking toggle, Email & Keys with',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1250);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final bloc = _TestPropertiesBloc([
      _sampleProperty(
        id: 'p-1',
        code: 'PROP-101',
        title: 'Sakar Heights',
        brokerage: 25000,
        isNegotiable: true,
        ownerEmail: 'sunil@example.com',
        keysWith: 'Owner',
      ),
    ]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Property'));
    await tester.pumpAndSettle();

    // Enter property name and go to Step 2
    await tester.enterText(find.byType(TextFormField).first, 'Emerald Residency');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Fill Address Street 1 on Step 2 and go to Step 3
    final street1Field = find.widgetWithText(TextFormField, 'Plot / unit no., society, street');
    await tester.enterText(street1Field, 'Plot 12, Science City');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Step 3: Rent terms 4 fields + Home details 4-col (Floor dropdown, Total floor, Bathrooms, Balconies)
    expect(find.text('Rent terms'), findsOneWidget);
    expect(find.textContaining('Deposit months', findRichText: true), findsOneWidget);
    expect(find.text('Deposit amount', findRichText: true), findsOneWidget);
    expect(find.text('Maintenance / month', findRichText: true), findsOneWidget);
    expect(find.text('Brokerage amount', findRichText: true), findsOneWidget);
    expect(find.text('Furnishing', findRichText: true), findsOneWidget);
    expect(find.text('Floor', findRichText: true), findsOneWidget);
    expect(find.text('Total floor', findRichText: true), findsOneWidget);
    expect(find.text('Bathrooms', findRichText: true), findsOneWidget);
    expect(find.text('Balconies', findRichText: true), findsOneWidget);

    // Parking defaults to Open -> Basement & Slot hidden, Property age visible
    expect(find.text('Parking', findRichText: true), findsOneWidget);
    expect(find.text('Basement', findRichText: true), findsNothing);
    expect(find.text('Slot', findRichText: true), findsNothing);
    expect(find.text('Property age', findRichText: true), findsOneWidget);

    // Floor uses NwDropdownField<String?> and opens popover with search (>8 items)
    final floorDropdown = find.descendant(
      of: find.ancestor(
        of: find.text('Floor', findRichText: true),
        matching: find.byType(NwFieldShell),
      ),
      matching: find.byType(NwDropdownField<String?>),
    );
    await tester.ensureVisible(floorDropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(floorDropdown.first);
    await tester.pumpAndSettle();
    expect(find.text('Ground (0)'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Search…'), findsOneWidget);
    await tester.tap(find.text('Ground (0)'));
    await tester.pumpAndSettle();

    // Switching Parking to Allocated shows Basement, Slot & Property age together
    final parkingDropdown = find.descendant(
      of: find.ancestor(
        of: find.text('Parking', findRichText: true),
        matching: find.byType(NwFieldShell),
      ),
      matching: find.byType(NwDropdownField<String>),
    );
    await tester.ensureVisible(parkingDropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(parkingDropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allocated').last);
    await tester.pumpAndSettle();
    expect(find.text('Basement', findRichText: true), findsOneWidget);
    expect(find.text('Slot', findRichText: true), findsOneWidget);
    expect(find.text('Property age', findRichText: true), findsOneWidget);

    // Switching Parking back to Open hides Basement and Slot while keeping Property age
    await tester.ensureVisible(parkingDropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(parkingDropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open').last);
    await tester.pumpAndSettle();
    expect(find.text('Basement', findRichText: true), findsNothing);
    expect(find.text('Slot', findRichText: true), findsNothing);
    expect(find.text('Property age', findRichText: true), findsOneWidget);

    // Fill required Step 3 fields (Rent price, Built-up area, Deposit months) before advancing
    final rentPriceField = find.descendant(
      of: find.ancestor(
        of: find.textContaining('Rent price', findRichText: true),
        matching: find.byType(NwFieldShell),
      ),
      matching: find.byType(TextFormField),
    );
    await tester.ensureVisible(rentPriceField.first);
    await tester.enterText(rentPriceField.first, '45000');

    final builtUpField = find.descendant(
      of: find.ancestor(
        of: find.textContaining('Built-up area', findRichText: true),
        matching: find.byType(NwFieldShell),
      ),
      matching: find.byType(TextFormField),
    );
    await tester.ensureVisible(builtUpField.first);
    await tester.enterText(builtUpField.first, '1250');

    final depositMonthsDropdown = find.descendant(
      of: find.ancestor(
        of: find.textContaining('Deposit months', findRichText: true),
        matching: find.byType(NwFieldShell),
      ),
      matching: find.byType(NwDropdownField<String?>),
    );
    await tester.ensureVisible(depositMonthsDropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(depositMonthsDropdown.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 Month').last);
    await tester.pumpAndSettle();

    // Advance to Step 4
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Contact info & visibility'), findsOneWidget);
    expect(find.text('Contact is', findRichText: true), findsNothing);
    expect(find.text('Alternate mobile', findRichText: true), findsNothing);
    expect(find.text('Best time to visit', findRichText: true), findsNothing);
    expect(find.text('Email', findRichText: true), findsOneWidget);
    expect(find.text('Referrer name / key collect', findRichText: true), findsOneWidget);
    expect(find.text('Keys with', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BuildPropertyDetailWidget displays Price Negotiable, Brokerage Amount, Email & Keys With',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prop = _sampleProperty(
      id: 'p-detail-1',
      code: 'PR-202',
      title: 'Amaltas Villa',
      brokerage: 45000,
      isNegotiable: true,
      ownerEmail: 'amaltas@example.com',
      keysWith: 'Security Guard',
      blockWing: 'Wing B',
      flatNo: '402',
      section: 'Section 3',
      addressStreet1: '12 SG Highway',
    );

    final roundTripped = prop.toLocal().toModel();
    expect(roundTripped.brokerage, 45000);
    expect(roundTripped.isNegotiable, isTrue);
    expect(roundTripped.ownerEmail, 'amaltas@example.com');
    expect(roundTripped.keysWith, 'Security Guard');
    expect(roundTripped.blockWing, 'Wing B');
    expect(roundTripped.flatNo, '402');
    expect(roundTripped.section, 'Section 3');
    expect(roundTripped.addressStreet1, '12 SG Highway');

    await tester.pumpWidget(
      _wrapApp(
        Scaffold(
          body: BuildPropertyDetailWidget(
            property: roundTripped,
            showHeaderClose: false,
          ),
        ),
        propertiesBloc: _TestPropertiesBloc([roundTripped]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Price Negotiable'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('Brokerage Amount'), findsOneWidget);
    expect(find.text('Block / Wing'), findsOneWidget);
    expect(find.text('Wing B'), findsOneWidget);
    expect(find.text('Flat Number'), findsOneWidget);
    expect(find.text('402'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('amaltas@example.com'), findsOneWidget);
    expect(find.text('Keys With'), findsOneWidget);
    expect(find.text('Security Guard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Property card 3-dot menu matches reference UI and shows only Message owner, Archive Property, and Delete',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1250);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final bloc = _TestPropertiesBloc([
      _sampleProperty(id: 'p-1', code: 'PROP-101', title: 'Sakar Heights'),
    ]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.scrollUntilVisible(
      find.byType(PvPropertyMoreMenu).first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(PvPropertyMoreMenu).first);
    await tester.pumpAndSettle();

    expect(find.text('Message owner'), findsOneWidget);
    expect(find.text('Archive Property'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Share Property'), findsNothing);
    expect(find.text('Edit'), findsNothing);

    await tester.tap(find.text('Archive Property'));
    await tester.pumpAndSettle();
    expect(find.text('Property PROP-101 moved to Archive.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Archived property shortlisted via heart icon appears in Shortlisted Properties tab',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1250);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final bloc = _TestPropertiesBloc([
      _sampleProperty(
        id: 'p-1',
        code: 'PR-1264',
        title: 'New Property',
        createdAt: DateTime(2026, 12, 10, 13),
      ),
      _sampleProperty(
        id: 'p-2',
        code: 'PR-1262',
        title: 'Swarnim Heights',
        createdAt: DateTime(2026, 12, 10, 12),
      ),
    ]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Shortlist PR-1262 while active
    bloc.add(ToggleBookmarkEvent('p-2', activeTab: 'All'));
    await tester.pump();

    // Archive PR-1264 via 3-dot menu
    await tester.scrollUntilVisible(
      find.byType(PvPropertyMoreMenu).first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(PvPropertyMoreMenu).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive Property'));
    await tester.pumpAndSettle();

    // Switch to Archive tab and click heart shortlist icon on PR-1264
    await tester.ensureVisible(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('PR-1264'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PR-1264'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byIcon(Icons.favorite_border_rounded).first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // Switch to Shortlisted Properties tab -> both active (PR-1262) and archived (PR-1264) appear
    await tester.ensureVisible(find.text('Shortlisted Properties'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shortlisted Properties'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('PR-1264'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('PR-1264'), findsOneWidget);
    expect(find.text('PR-1262'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Table view matches properties.html layout without overflow when Share toggle & action icons are shown',
      (tester) async {
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final sharing = PropertySharingController.instance;
    final prevCanManage = sharing.canManage;
    final prevCanManageProps = sharing.canManageProperties;
    final prevShareRent = sharing.shareRent;
    sharing.setTestState(
      canManage: false,
      canManageProperties: false,
      shareRent: false,
      loadedForUserId: 'admin-1',
    );
    PropertyNotesController.instance
        .setTestState(enabled: true, counts: {'p-tbl-1': 3});
    addTearDown(() {
      sharing.setTestState(
        canManage: prevCanManage,
        canManageProperties: prevCanManageProps,
        shareRent: prevShareRent,
        loadedForUserId: null,
      );
      PropertyNotesController.instance.setTestState(enabled: false, counts: {});
    });

    final sample = _sampleProperty(
      id: 'p-tbl-1',
      code: 'PR-1261',
      title: 'Status Elysium',
      createdAt: DateTime(2026, 12, 10, 12),
    ).copyWith(adminId: 'admin-1');
    final bloc = _TestPropertiesBloc([sample]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.ensureVisible(find.text('Table'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Table'));
    await tester.pumpAndSettle();

    // Simulate async PropertySharingController completion after Table view is open
    sharing.setTestState(
      canManage: true,
      canManageProperties: true,
      shareRent: true,
      loadedForUserId: 'admin-1',
    );
    await tester.pumpAndSettle();

    // Verify at narrower 1280px desktop width with zero overflow
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();

    expect(find.byType(PvPropertiesTableView), findsOneWidget);
    expect(find.text('PROPERTY'), findsOneWidget);
    expect(find.text('RENT / MONTH'), findsOneWidget);
    expect(find.text('FURNISHING'), findsOneWidget);
    expect(find.text('STATUS'), findsOneWidget);
    expect(find.text('OWNER · LISTED BY'), findsOneWidget);
    expect(find.text('ACTIONS'), findsOneWidget);

    // Formatted Indian rent price without redundant / month stacked text
    expect(find.text('₹55,000'), findsOneWidget);
    expect(find.text('/ month'), findsNothing);

    // Share toggle pill & compact Notes icon (with count badge) sit in stacked 2-row Actions column
    final shareToggleFinder = find.text('Share with Others in Network');
    final notesIconFinder = find.byIcon(Icons.note_add_outlined);
    expect(shareToggleFinder, findsOneWidget);
    expect(notesIconFinder, findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    final shareBox = tester.getRect(shareToggleFinder);
    final notesBox = tester.getRect(notesIconFinder);
    expect(notesBox.top, greaterThan(shareBox.bottom));

    // Table view Status field uses PvFilterSelect (.pkd-tr.solo.pv-stsel) with animated popover
    final statusDropdown = find.descendant(
      of: find.byType(PvPropertiesTableView),
      matching: find.byType(PvFilterSelect<String>),
    );
    expect(statusDropdown, findsOneWidget);
    await tester.tap(statusDropdown);
    await tester.pumpAndSettle();
    expect(find.text('To Be Available'), findsOneWidget);
    expect(find.text('Rented Out'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Icon && w.icon == Icons.check_rounded && w.size == 14,
      ),
      findsOneWidget,
    );

    // Dismiss dropdown cleanly
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('To Be Available'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cards view status pill & Export button open reference dropdown popovers',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final sample = _sampleProperty(
      id: 'p-card-1',
      code: 'PR-1261',
      title: 'Status Elysium',
      createdAt: DateTime(2026, 12, 10, 12),
    );
    final bloc = _TestPropertiesBloc([sample]);

    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 1. Export dropdown menu (.ex-menu)
    expect(find.byType(PvExportMenuButton), findsOneWidget);
    await tester.tap(find.byType(PvExportMenuButton));
    await tester.pumpAndSettle();
    expect(find.text('EXPORT'), findsOneWidget);
    expect(find.text('1 rows'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
    expect(find.text('Formatted report to share or print'), findsOneWidget);
    expect(find.text('Excel (.xlsx)'), findsOneWidget);
    expect(find.text('One sheet per section'), findsOneWidget);
    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('Plain data for any tool'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Excel (.xlsx)'), findsNothing);

    // View Details button on card footer stays compact on the left (not full-width stretched)
    final viewDetailsBtn = find.ancestor(
      of: find.text('View Details'),
      matching: find.byType(PvHeaderButton),
    );
    expect(viewDetailsBtn, findsOneWidget);
    expect(tester.getSize(viewDetailsBtn).width, lessThan(220));

    // 2. Cards view Status pill & Listed On portal pill both open PvFilterSelect (.pkd-pop)
    final cardSelects = find.descendant(
      of: find.byType(PvPropertyCardShell),
      matching: find.byType(PvFilterSelect<String>),
    );
    expect(cardSelects, findsNWidgets(2));

    // Listed On portal dropdown
    await tester.ensureVisible(cardSelects.first);
    await tester.pumpAndSettle();
    await tester.tap(cardSelects.first);
    await tester.pumpAndSettle();
    expect(find.text('MagicBricks'), findsOneWidget);
    expect(find.text('99acres'), findsOneWidget);
    expect(find.text('housing.com'), findsOneWidget);
    expect(find.text('Other...'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Status pill dropdown
    await tester.tap(cardSelects.last);
    await tester.pumpAndSettle();
    expect(find.text('To Be Available'), findsOneWidget);
    expect(find.text('Rented Out'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Icon && w.icon == Icons.check_rounded && w.size == 14,
      ),
      findsOneWidget,
    );

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Map view detail card hides Bedrooms for Commercial/Industrial/Land & Plot and shows category specs',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final shop = _sampleProperty(
      id: 'p-comm-1',
      code: 'PR-1246',
      title: 'The Spire',
      category: 'Commercial',
      price: 50000,
    ).copyWith(propertyTypeName: 'Shop', bedrooms: 1);

    final bloc = _TestPropertiesBloc([shop]);
    await tester.pumpWidget(_wrapApp(const PropertiesScreen(), propertiesBloc: bloc));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Commercial').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('₹50k').first);
    await tester.pumpAndSettle();

    expect(find.text('Property type'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Bedrooms'), findsNothing);
    expect(find.text('1 BHK'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Redesigned View Details UI renders reference layout sections, sidebar, and shortlist interaction on desktop and mobile',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prop = _sampleProperty(
      id: 'p-vd-1',
      code: 'PR-1261',
      title: 'Status Elysium',
      price: 34000,
      brokerage: 15000,
      isNegotiable: true,
      ownerEmail: 'owner@example.com',
      keysWith: 'Office',
    ).copyWith(areaName: 'Gota');

    await tester.pumpWidget(
      _wrapApp(
        Scaffold(
          body: BuildPropertyDetailWidget(
            property: prop,
            showHeaderClose: true,
          ),
        ),
        propertiesBloc: _TestPropertiesBloc([prop]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit Property'), findsOneWidget);
    expect(find.text('Need help? Chat with support'), findsOneWidget);
    expect(find.text('MONTHLY RENT'), findsOneWidget);
    expect(find.text('Pricing & Listing'), findsOneWidget);
    expect(find.text('Specifications & Floor Details'), findsOneWidget);
    expect(find.text('Location & Address'), findsOneWidget);
    expect(find.text('Open in Maps'), findsOneWidget);
    expect(find.text('Contacts & Key Management'), findsOneWidget);
    expect(find.text('🔒 Internal only'), findsOneWidget);
    expect(find.text('Contact Sales Person'), findsNWidgets(2));
    expect(find.text('Your Sales Contact'), findsNothing);
    expect(find.text('Quick Actions'), findsOneWidget);
    expect(find.text('WhatsApp share'), findsNothing);
    expect(find.text('Schedule visit'), findsNothing);
    expect(find.text('Match leads'), findsOneWidget);
    expect(find.text('Shortlist'), findsOneWidget);
    expect(find.text('Shortlisted Properties'), findsOneWidget);
    expect(find.text('Explore Options in Gota'), findsOneWidget);
    expect(find.text('Other inventory in this locality'), findsOneWidget);
    expect(find.text('Report an issue / Feedback'), findsNothing);
    expect(find.text('PropKart Expert Pro'), findsOneWidget);
    expect(find.text('PropKart Expert Pro · ☆ 4.8'), findsNothing);

    // Explore Options tabs are clickable even after scrolling (sticky sidebar)
    await tester.scrollUntilVisible(
      find.text('Commercial'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Commercial'));
    await tester.pumpAndSettle();
    expect(find.text('Offices for Rent'), findsOneWidget);

    // Test mobile layout as well
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Pricing & Listing'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pricing & Listing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Long Description and Internal Remark collapse with View button and expand on tap',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const longRemark =
        'Line 1: Bedroom with king bed\n'
        'Line 2: Living room sofa set\n'
        'Line 3: Modular kitchen\n'
        'Line 4: Balcony and utility area\n'
        'Line 5: Covered basement parking';

    final prop = _sampleProperty(
      id: 'p-long-1',
      code: 'PR-1262',
      title: 'Swarnim Heights',
      price: 26000,
    ).copyWith(remarks: longRemark, description: longRemark);

    await tester.pumpWidget(
      _wrapApp(
        Scaffold(
          body: BuildPropertyDetailWidget(
            property: prop,
            showHeaderClose: false,
          ),
        ),
        propertiesBloc: _TestPropertiesBloc([prop]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('View'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('View').first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('View').first);
    await tester.pumpAndSettle();
    expect(find.text('Show less'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PvSharePropertiesDialog matches reference UI without photos checkbox or Link works for / Client mobile fields',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final props = [
      _sampleProperty(id: 'p-s1', code: 'PR-1261', title: 'Status Elysium', price: 34000),
      _sampleProperty(id: 'p-s2', code: 'PR-1260', title: 'Sakar Heights', price: 40000),
    ];

    await tester.pumpWidget(
      _wrapApp(
        Scaffold(
          body: PvSharePropertiesDialog(
            initialProperties: props,
            headlineBuilder: (p) => '${p.bedrooms} BHK in Shela',
          ),
        ),
        propertiesBloc: _TestPropertiesBloc(props),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Share 2 properties'), findsOneWidget);
    expect(find.text('Send as a PDF brochure or as a link the client can open'), findsOneWidget);
    expect(find.text('Share PDF'), findsOneWidget);
    expect(find.text('Generate link'), findsOneWidget);
    expect(find.text('Include property photos and videos'), findsNothing);
    expect(find.text('Link works for'), findsNothing);
    expect(find.text('Client mobile (optional)'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
