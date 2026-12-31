import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/design_system/mobile/mobile.dart';
import 'package:propkart/core/security/access_control_bloc.dart';
import 'package:propkart/core/security/permission_matrix_service.dart';
import 'package:propkart/core/security/role_guard.dart';
import 'package:propkart/core/theme/theme_manager.dart';
import 'package:propkart/features/auth/bloc/auth_bloc.dart';
import 'package:propkart/features/auth/models/user_model.dart';
import 'package:propkart/features/campaign/bloc/campaign_leads_bloc.dart';
import 'package:propkart/features/requirements/bloc/requirements_bloc.dart';
import 'package:propkart/features/requirements/models/requirement_model.dart';
import 'package:propkart/features/requirements/screens/requirements_screen.dart';
import 'package:propkart/features/requirements/widgets/leads_ui/leads_widgets.dart';
import 'package:propkart/features/users/bloc/users_bloc.dart';
import 'package:propkart/features/users/models/user_model.dart' as users_model;

class _FakeAuthBloc extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _FakeAuthBloc(UserModel user) : super(Authenticated(user: user)) {
    on<AuthEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUsersBloc extends Bloc<UsersEvent, UsersState> implements UsersBloc {
  _FakeUsersBloc(List<users_model.UserModel> users)
      : super(UsersLoaded(users: users, roles: const [])) {
    on<UsersEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequirementsBloc extends Bloc<RequirementsEvent, RequirementsState>
    implements RequirementsBloc {
  final List<RequirementsEvent> events = [];

  _FakeRequirementsBloc(List<RequirementModel> reqs)
      : super(RequirementsLoaded(requirements: reqs)) {
    on<RequirementsEvent>((event, emit) {
      events.add(event);
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCampaignLeadsBloc
    extends Bloc<CampaignLeadsEvent, CampaignLeadsState>
    implements CampaignLeadsBloc {
  _FakeCampaignLeadsBloc()
      : super(const CampaignLeadsState(status: CampaignLeadsStatus.success)) {
    on<CampaignLeadsEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAccessControlBloc
    extends Bloc<AccessControlEvent, AccessControlState>
    implements AccessControlBloc {
  _FakeAccessControlBloc()
      : super(AccessControlLoaded(
          controls: const {'*'},
          isSuperAdmin: true,
          role: 'Admin',
          updatedAt: DateTime(2026, 12, 10),
        )) {
    on<AccessControlEvent>((event, emit) {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late UserModel adminUser;
  late List<users_model.UserModel> sampleUsers;
  late List<RequirementModel> sampleLeads;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    // Initialize singleton outside test FakeAsync zone so its 2-minute poll timer
    // does not trip test framework pending-timer assertions.
    PermissionMatrixService.instance;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ThemeManager().setDarkMode(false);
    ThemeManager().setRentMode(true);

    adminUser = const UserModel(
      id: 'admin-1',
      email: 'admin@propkart.test',
      fullName: 'Propkart Admin',
      role: 'Admin',
      permissions: ['admin', 'requirements', 'properties', 'leads'],
    );
    RoleGuard.currentUser = adminUser;

    sampleUsers = const [
      users_model.UserModel(
        id: 'sales-1',
        roleId: 'role-sales',
        roleName: 'Sales',
        fullName: 'Rajan Purani',
        email: 'rajan@propkart.test',
        mobile: '9876500001',
        isActive: true,
      ),
      users_model.UserModel(
        id: 'sales-2',
        roleId: 'role-sales',
        roleName: 'Sales',
        fullName: 'Viral Jadeja',
        email: 'viral@propkart.test',
        mobile: '9876500002',
        isActive: true,
      ),
    ];

    final now = DateTime(2026, 12, 10, 11, 30);
    sampleLeads = [
      RequirementModel(
        id: 'req-1',
        clientName: 'DrHani Chaudhary',
        clientMobile: '9898981111',
        categoryId: 'cat-res',
        categoryName: 'Residential',
        propertyTypeId: 'pt-flat',
        propertyTypeName: 'Apartment',
        configurationId: 'cfg-2',
        configurationName: '2 BHK',
        listingTypeName: 'Rent',
        minBudget: 25000,
        maxBudget: 35000,
        areaIds: const ['a-1'],
        areaNames: const ['Gota'],
        status: 'Not Started',
        createdAt: now,
        assignedTo: 'sales-1',
        assigneeName: 'Rajan Purani',
        createdBy: 'admin-1',
        creatorName: 'Propkart Admin',
        leadSource: 'META',
      ),
      RequirementModel(
        id: 'req-2',
        clientName: 'Aarav Patel',
        clientMobile: '9898982222',
        categoryId: 'cat-res',
        categoryName: 'Residential',
        propertyTypeId: 'pt-villa',
        propertyTypeName: '',
        configurationId: 'cfg-3',
        configurationName: '3 BHK',
        listingTypeName: 'Rent',
        minBudget: 40000,
        maxBudget: 55000,
        areaIds: const ['a-2'],
        areaNames: const ['Science City'],
        status: 'Interested',
        createdAt: now.subtract(const Duration(hours: 2)),
        assignedTo: 'sales-2',
        assigneeName: 'Viral Jadeja',
        createdBy: 'admin-1',
        creatorName: 'Propkart Admin',
        leadSource: 'HOUSING',
      ),
      RequirementModel(
        id: 'req-won',
        clientName: 'Meera Shah',
        clientMobile: '9898983333',
        categoryId: 'cat-res',
        categoryName: 'Residential',
        propertyTypeId: 'pt-flat',
        propertyTypeName: 'Apartment',
        configurationId: 'cfg-2',
        configurationName: '2 BHK',
        listingTypeName: 'Rent',
        minBudget: 22000,
        maxBudget: 26000,
        areaIds: const ['a-1'],
        areaNames: const ['Gota'],
        status: 'Won',
        createdAt: now.subtract(const Duration(days: 1)),
        assignedTo: 'sales-1',
        assigneeName: 'Rajan Purani',
        createdBy: 'admin-1',
        creatorName: 'Propkart Admin',
      ),
    ];
  });

  Widget buildHarness({
    required _FakeRequirementsBloc reqBloc,
    bool dark = false,
  }) {
    final router = GoRouter(
      initialLocation: '/requirements',
      routes: [
        GoRoute(
          path: '/requirements',
          builder: (context, state) => MultiBlocProvider(
            providers: [
              BlocProvider<AuthBloc>.value(value: _FakeAuthBloc(adminUser)),
              BlocProvider<UsersBloc>.value(
                value: _FakeUsersBloc(sampleUsers),
              ),
              BlocProvider<RequirementsBloc>.value(value: reqBloc),
              BlocProvider<CampaignLeadsBloc>.value(
                value: _FakeCampaignLeadsBloc(),
              ),
              BlocProvider<AccessControlBloc>.value(
                value: _FakeAccessControlBloc(),
              ),
            ],
            child: const RequirementsScreen(),
          ),
        ),
        GoRoute(
          path: '/requirements/touched-leads',
          builder: (context, state) => const Scaffold(body: Text('Touched Leads')),
        ),
      ],
    );

    return MaterialApp.router(
      routerConfig: router,
      theme: dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
    );
  }

  testWidgets(
      'Desktop 1400x950 renders leads.html split layout, dropdowns, quick actions, inspector, sort, table switcher, and pager',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final reqBloc = _FakeRequirementsBloc(sampleLeads);
    await tester.pumpWidget(buildHarness(reqBloc: reqBloc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 1. Header & tabs with count badges
    expect(find.text('Leads'), findsWidgets);
    expect(find.text('Add Lead'), findsOneWidget);
    expect(find.byType(LeadsTabButton), findsWidgets);

    // Switch to Requirement Leads card to view Leads split + filters UI
    await tester.tap(find.text('Requirement Leads'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 2. Quick action cards
    expect(find.text('Not started yet'), findsOneWidget);
    expect(find.text('Needs more details'), findsOneWidget);
    expect(find.text('Matches ready to share'), findsOneWidget);

    // 3. Split view List + Sticky Inspector
    expect(find.byType(LeadsDesktopListCard), findsNWidgets(2));
    expect(find.byType(LeadsDetailInspector), findsOneWidget);
    expect(find.byType(LeadsPagerBar), findsOneWidget);

    // Clicking second lead updates inspector
    await tester.ensureVisible(find.text('Aarav Patel').first);
    await tester.tap(find.text('Aarav Patel').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Not specified — ask the client'), findsOneWidget);

    // Quick note save dispatches UpdateRequirementEvent
    await tester.ensureVisible(find.byType(TextField).last);
    await tester.enterText(
      find.byType(TextField).last,
      'Client confirmed Saturday visit',
    );
    await tester.ensureVisible(find.text('Save').last);
    await tester.tap(find.text('Save').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      reqBloc.events.whereType<UpdateRequirementEvent>().length,
      greaterThanOrEqualTo(1),
    );

    // Sort dropdown opens and switches to Name A–Z
    await tester.ensureVisible(find.text('Newest first'));
    await tester.tap(find.text('Newest first'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Name A–Z').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('name a–z'), findsOneWidget);

    // Animated Status dropdown opens and selects Interested
    await tester.ensureVisible(find.text('Status').first);
    await tester.tap(find.text('Status').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Interested').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(LeadsDesktopListCard), findsOneWidget);

    // Clear filters restores all 2 active leads
    await tester.ensureVisible(find.text('Clear filters'));
    await tester.tap(find.text('Clear filters'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(LeadsDesktopListCard), findsNWidgets(2));

    // Switch to Table view and back
    await tester.ensureVisible(find.text('Table'));
    await tester.tap(find.text('Table'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(LeadsDesktopListCard), findsNothing);
    await tester.ensureVisible(find.text('List + details'));
    await tester.tap(find.text('List + details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(LeadsDesktopListCard), findsNWidgets(2));
  });

  testWidgets('Mobile 360x780 dark mode renders cleanly without overflows',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    ThemeManager().setDarkMode(true);

    final reqBloc = _FakeRequirementsBloc(sampleLeads);
    await tester.pumpWidget(buildHarness(reqBloc: reqBloc, dark: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(MobileScreenScaffold), findsOneWidget);
    await tester.tap(find.text('Requirement Leads'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Leads'), findsWidgets);
  });
}
