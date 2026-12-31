import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/api/dio_client.dart';
import 'package:propkart/core/security/role_guard.dart';
import 'package:propkart/features/auth/models/user_model.dart' as auth;
import 'package:propkart/features/users/screens/user_tree_screen.dart';
import 'package:propkart/features/users/widgets/employees_ui/employees_widgets.dart';

void main() {
  const adminUser = auth.UserModel(
    id: 'admin-self',
    email: 'admin@nbpropertytech.com',
    fullName: 'Propkart Admin',
    role: 'Admin',
    organizationName: 'NB PropertyTech',
    permissions: ['admin', 'users.read', 'users', 'properties', 'requirements'],
    mfaEnabled: false,
  );

  const superAdminUser = auth.UserModel(
    id: 'sa-1',
    email: 'super@nbpropertytech.com',
    fullName: 'Platform Owner',
    role: 'Super Admin',
    organizationName: 'NB PropertyTech',
    permissions: ['admin', 'users.read', 'users'],
    mfaEnabled: false,
  );

  final sampleUsersJson = [
    {
      'id': 'admin-self',
      'full_name': 'Propkart Admin',
      'email': 'admin@nbpropertytech.com',
      'mobile': '9898000001',
      'is_active': true,
      'role': {'id': 'r-admin', 'name': 'Admin'},
      'roles': {'id': 'r-admin', 'name': 'Admin'},
      'parent_user_id': 'sa-1',
    },
    {
      'id': 'u-tele-1',
      'full_name': 'Prexa Vithalapara',
      'email': 'prexa@nbpropertytech.com',
      'mobile': '8320979323',
      'is_active': false,
      'roles': {'id': 'r-tele', 'name': 'Telecaller'},
      'admin_id': 'admin-self',
    },
    {
      'id': 'u-sales-1',
      'full_name': 'Rajan Purani',
      'email': 'rajan@nbpropertytech.com',
      'mobile': '6357993704',
      'is_active': true,
      'roles': {'id': 'r-sales', 'name': 'Sales'},
      'admin_id': 'admin-self',
    },
    {
      'id': 'u-sales-2',
      'full_name': 'Viral Jadeja',
      'email': 'viral@nbpropertytech.com',
      'mobile': '9016134878',
      'is_active': true,
      'roles': {'id': 'r-sales', 'name': 'Sales'},
      'admin_id': 'admin-self',
    },
  ];

  late Interceptor usersInterceptor;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    RoleGuard.currentUser = adminUser;
    RoleGuard.canAction('page.employees.add');
  });

  setUp(() {
    usersInterceptor = InterceptorsWrapper(
      onRequest: (options, handler) {
        final search =
            (options.queryParameters['search'] ?? '').toString().toLowerCase();
        final filtered = search.isEmpty
            ? sampleUsersJson
            : sampleUsersJson.where((u) {
                return u['full_name'].toString().toLowerCase().contains(search) ||
                    u['email'].toString().toLowerCase().contains(search);
              }).toList();
        handler.resolve(
          Response(
            requestOptions: options,
            data: {
              'status': 'success',
              'data': {'users': filtered},
            },
            statusCode: 200,
          ),
        );
      },
    );
    DioClient.dio.interceptors.insert(0, usersInterceptor);
  });

  tearDown(() {
    DioClient.dio.interceptors.remove(usersInterceptor);
    RoleGuard.currentUser = adminUser;
  });

  testWidgets(
    'UserTreeScreen Admin view renders employee-tree.html KPIs, Tree graph, List table and search',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      RoleGuard.currentUser = adminUser;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: const UserTreeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Breadcrumb & header
      expect(find.text('Employees'), findsOneWidget);
      expect(find.text('Team tree'), findsNWidgets(2));
      expect(
        find.text('Who reports to whom, and who is active right now.'),
        findsOneWidget,
      );

      // Segmented toggle + 4 KPI cards
      expect(find.byType(EmSegmentedToggle), findsOneWidget);
      expect(find.byType(EmKpiCard), findsNWidgets(4));
      expect(find.text('Total people'), findsOneWidget);
      expect(find.text('Salespeople'), findsOneWidget);
      expect(find.text('Telecallers'), findsOneWidget);

      // Tree hierarchy groups & nodes: Admin root + role-wise employees only (no Administrators or Others group)
      expect(find.text('NB PropertyTech'), findsWidgets);
      expect(find.text('Propkart Admin · 3 employees'), findsOneWidget);
      expect(find.textContaining('ADMINISTRATORS'), findsNothing);
      expect(find.textContaining('OTHERS'), findsNothing);
      expect(find.text('TELECALLERS · 1'), findsOneWidget);
      expect(find.text('SALESPERSONS · 2'), findsOneWidget);
      expect(find.text('Rajan Purani'), findsOneWidget);
      expect(find.text('Prexa Vithalapara'), findsOneWidget);
      // Admin card itself must not appear as an employee node
      expect(find.text('admin@nbpropertytech.com'), findsNothing);

      // Switch to List view
      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();

      expect(find.text('PERSON'), findsOneWidget);
      expect(find.text('ROLE'), findsOneWidget);
      expect(find.text('REPORTS TO'), findsOneWidget);
      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('Rajan Purani'), findsOneWidget);

      // Search filters results
      await tester.enterText(
        find.widgetWithText(TextField, 'Search name, role, email or phone...'),
        'Prexa',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Prexa Vithalapara'), findsOneWidget);
      expect(find.text('Rajan Purani'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UserTreeScreen Super Admin view & Mobile 360px Dark Mode render without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      RoleGuard.currentUser = superAdminUser;

      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.dark,
          theme: ThemeData.light(useMaterial3: true),
          darkTheme: ThemeData.dark(useMaterial3: true),
          home: const UserTreeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Users'), findsOneWidget);
      expect(find.text('User tree'), findsNWidgets(2));
      expect(find.text('Propkart Admin'), findsOneWidget);
      expect(find.text('Rajan Purani'), findsOneWidget);

      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();
      expect(find.text('Rajan Purani'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
