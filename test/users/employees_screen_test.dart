import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/api/dio_client.dart';
import 'package:propkart/core/security/role_guard.dart';
import 'package:propkart/features/auth/bloc/auth_bloc.dart';
import 'package:propkart/features/auth/models/user_model.dart' as auth;
import 'package:propkart/features/users/bloc/users_bloc.dart';
import 'package:propkart/features/users/models/user_model.dart';
import 'package:propkart/features/users/screens/users_screen.dart';
import 'package:propkart/features/users/widgets/employees_ui/employees_widgets.dart';

class _FakeAuthBloc extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _FakeAuthBloc(auth.UserModel user) : super(Authenticated(user: user));
}

class _FakeUsersBloc extends Bloc<UsersEvent, UsersState> implements UsersBloc {
  final List<UsersEvent> events = [];

  _FakeUsersBloc(List<UserModel> users, List<RoleModel> roles)
      : super(UsersLoaded(users: users, roles: roles)) {
    on<FetchUsers>((event, emit) {
      events.add(event);
    });
    on<CreateUserRequested>((event, emit) {
      events.add(event);
    });
    on<ToggleUserStatusRequested>((event, emit) {
      events.add(event);
    });
    on<DeleteUserRequested>((event, emit) {
      events.add(event);
    });
    on<UpdateUserRequested>((event, emit) {
      events.add(event);
    });
  }
}

void main() {
  const adminUser = auth.UserModel(
    id: 'admin-self',
    email: 'admin@propkart.test',
    fullName: 'Propkart Admin',
    role: 'Admin',
    permissions: ['admin', 'users.read', 'users', 'properties', 'requirements'],
    mfaEnabled: false,
  );

  final sampleRoles = const [
    RoleModel(id: 'role-sales', name: 'Sales', description: 'Sales'),
    RoleModel(
      id: 'role-tele',
      name: 'Telecaller',
      description: 'Telecaller',
    ),
    RoleModel(id: 'role-admin', name: 'Admin', description: 'Admin'),
  ];

  final sampleUsers = const [
    UserModel(
      id: 'admin-self',
      roleId: 'role-admin',
      roleName: 'Admin',
      fullName: 'Propkart Admin',
      email: 'admin@propkart.test',
      mobile: '9898000001',
      isActive: true,
    ),
    UserModel(
      id: 'u-1',
      roleId: 'role-sales',
      roleName: 'Sales',
      fullName: 'Rajan Purani',
      email: 'rajan@nbpropertytech.com',
      mobile: '6357993704',
      isActive: true,
    ),
    UserModel(
      id: 'u-2',
      roleId: 'role-tele',
      roleName: 'Telecaller',
      fullName: 'Prexa Vithalapara',
      email: 'prexa@nbpropertytech.com',
      mobile: '8320979323',
      isActive: false,
    ),
  ];

  late Interceptor resetInterceptor;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    RoleGuard.currentUser = adminUser;
    RoleGuard.canAction('page.employees.add');
    RoleGuard.canAction('page.employees.edit');
    RoleGuard.canAction('page.employees.delete');
    RoleGuard.canAction('page.employees.active_toggle');
    RoleGuard.canAction('page.employees.details');
    RoleGuard.canAction('page.employees.tree');
    RoleGuard.canAction('page.lead_allocation');
  });

  setUp(() {
    resetInterceptor = InterceptorsWrapper(
      onRequest: (options, handler) {
        final path = options.path;
        if (path.contains('/properties')) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'status': 'success',
                'data': {
                  'properties': [
                    {
                      'id': 'prop-1',
                      'property_code': 'PK-101',
                      'title': '3 BHK in Gota',
                      'price': 22000,
                      'bedrooms': 3,
                      'area_name': 'Gota',
                      'listing_type_name': 'Rent',
                      'property_type_name': 'Apartment',
                      'created_by': 'u-1',
                      'created_by_name': 'Rajan Purani',
                    },
                  ],
                },
              },
              statusCode: 200,
            ),
          );
          return;
        }
        if (path.contains('/requirements')) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'status': 'success',
                'data': {
                  'requirements': [
                    {
                      'id': 'req-1',
                      'client_name': 'Client 1',
                      'client_mobile': '9898000001',
                      'status': 'Follow-up',
                      'created_by': 'u-1',
                      'assigned_to': 'u-1',
                    },
                    {
                      'id': 'req-2',
                      'client_name': 'Client 2',
                      'client_mobile': '9898000002',
                      'status': 'Assigned',
                      'created_by': 'u-1',
                      'assigned_to': 'u-1',
                    },
                  ],
                },
              },
              statusCode: 200,
            ),
          );
          return;
        }
        handler.resolve(
          Response(
            requestOptions: options,
            data: {
              'status': 'success',
              'data': {'resets': []},
            },
            statusCode: 200,
          ),
        );
      },
    );
    DioClient.dio.interceptors.insert(0, resetInterceptor);
  });

  tearDown(() {
    DioClient.dio.interceptors.remove(resetInterceptor);
  });

  testWidgets(
    'Employees screen matches employees.html layout and + Add Employee dialog has profile photo, Password label, and omits Works on / Max leads / Login access',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authBloc = _FakeAuthBloc(adminUser);
      final usersBloc = _FakeUsersBloc(sampleUsers, sampleRoles);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<UsersBloc>.value(value: usersBloc),
          ],
          child: MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: const UsersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Header & KPI cards & table columns matching employees.html
      expect(find.text('Employees'), findsWidgets);
      expect(find.text('Employee Tree'), findsOneWidget);
      expect(find.text('Lead allocation rules'), findsOneWidget);
      expect(find.text('Add Employee'), findsOneWidget);

      // Verify Employee Tree sits directly to the left of Lead allocation rules in top header
      final treeRect = tester.getRect(find.text('Employee Tree'));
      final rulesRect = tester.getRect(find.text('Lead allocation rules'));
      final addRect = tester.getRect(find.text('Add Employee'));
      expect(treeRect.right < rulesRect.left, isTrue);
      expect(rulesRect.right < addRect.left, isTrue);
      expect((treeRect.center.dy - rulesRect.center.dy).abs() < 6, isTrue);
      expect(find.text('Password requests'), findsOneWidget);
      expect(find.text('EMPLOYEE'), findsOneWidget);
      expect(find.text('ROLE'), findsOneWidget);
      expect(find.text('CONTACT'), findsNWidgets(2));
      expect(find.text('LOGIN ACCESS'), findsOneWidget);
      expect(find.byType(EmKpiCard), findsNWidgets(5));
      expect(find.byType(EmDetailPanel), findsOneWidget);
      expect(find.text('WORKLOAD'), findsOneWidget);
      expect(find.text('Total leads'), findsOneWidget);
      expect(find.text('Follow-ups due'), findsOneWidget);
      expect(find.text('Deals won'), findsOneWidget);
      expect(find.text('Property added'), findsOneWidget);
      expect(find.text('Allocated now'), findsNothing);
      expect(find.text('Added leads'), findsNothing);
      // Verify real mocked counts inside EmDetailPanel (2 total leads, 1 follow-up due, 0 deals won, 1 property added)
      final detPanel = find.byType(EmDetailPanel);
      expect(find.descendant(of: detPanel, matching: find.text('2')), findsOneWidget);
      expect(find.descendant(of: detPanel, matching: find.text('1')), findsNWidgets(2));
      expect(find.descendant(of: detPanel, matching: find.text('0')), findsOneWidget);
      expect(find.text('Reset password'), findsOneWidget);
      expect(find.text('Remove employee'), findsOneWidget);
      expect(find.text('Open full profile →'), findsOneWidget);
      expect(find.text('rajan@nbpropertytech.com'), findsWidgets);
      expect(find.byType(EmRoleSummaryCard), findsNWidgets(3));
      expect(find.text('Admins'), findsNothing);
      // Bottom-right Administrators summary shows only the admin count (no + Add administrator / empty box)
      expect(find.text('+ Add administrator'), findsNothing);
      expect(find.textContaining('No administrators yet'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(EmRoleSummaryCard).last,
          matching: find.text('1'),
        ),
        findsOneWidget,
      );

      // Open + Add Employee dialog
      await tester.tap(find.text('Add Employee'));
      await tester.pumpAndSettle();

      expect(find.text('Add employee'), findsNWidgets(2));
      expect(
        find.widgetWithText(FilledButton, 'Add employee'),
        findsOneWidget,
      );
      expect(
        find.text(
          'They get a login and start receiving work based on Lead Allocation rules.',
        ),
        findsOneWidget,
      );
      // Profile photo add option present
      expect(find.text('Employee profile photo'), findsOneWidget);
      expect(find.byIcon(Icons.camera_alt_rounded), findsOneWidget);

      // Required fields present & Temporary password renamed to Password
      expect(find.text('Full name *'), findsOneWidget);
      expect(find.text('Role *'), findsOneWidget);
      expect(find.text('Email (login ID) *'), findsOneWidget);
      expect(find.text('Mobile *'), findsOneWidget);
      expect(find.text('Password *'), findsOneWidget);

      // Removed fields MUST NOT be shown
      expect(find.textContaining('Temporary password'), findsNothing);
      expect(find.textContaining('Works on'), findsNothing);
      expect(find.textContaining('Max leads at a time'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Login access'),
        ),
        findsNothing,
      );

      // Verify custom Role dropdown (.pkd popover) & select Telecaller
      final roleDropdownFinder = find.byType(EmSelectDropdown<String>);
      expect(roleDropdownFinder, findsOneWidget);
      await tester.tap(roleDropdownFinder);
      await tester.pumpAndSettle();

      // Overlay popover displays checkmark next to selected Sales + Telecaller option
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Telecaller').last);
      await tester.pumpAndSettle();

      // Fill and submit form
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter complete name'),
        'Rakesh Jadav',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'user@nbrealty.com'),
        'rakesh@nbpropertytech.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 9876543210'),
        '9227087898',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Min 8 characters'),
        'Secret@123',
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Add employee'));
      await tester.pumpAndSettle();

      final created = usersBloc.events.whereType<CreateUserRequested>().toList();
      expect(created.length, 1);
      expect(created.first.userData['full_name'], 'Rakesh Jadav');
      expect(created.first.userData['email'], 'rakesh@nbpropertytech.com');
      expect(created.first.userData['mobile'], '9227087898');
      expect(created.first.userData['password'], 'Secret@123');
      expect(created.first.userData['role_id'], 'role-tele');

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobile 360px Dark Mode Employees screen and + Add Employee dialog render cleanly without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authBloc = _FakeAuthBloc(adminUser);
      final usersBloc = _FakeUsersBloc(sampleUsers, sampleRoles);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<UsersBloc>.value(value: usersBloc),
          ],
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            theme: ThemeData.light(useMaterial3: true),
            darkTheme: ThemeData.dark(useMaterial3: true),
            home: const UsersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rajan Purani'), findsWidgets);
      expect(find.text('Prexa Vithalapara'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Add Employee'));
      await tester.pumpAndSettle();
      expect(find.text('Password *'), findsOneWidget);
      expect(find.text('Employee profile photo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
