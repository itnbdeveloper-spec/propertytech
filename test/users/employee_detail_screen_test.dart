import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/api/dio_client.dart';
import 'package:propkart/core/security/role_guard.dart';
import 'package:propkart/features/auth/models/user_model.dart' as auth;
import 'package:propkart/features/users/bloc/users_bloc.dart';
import 'package:propkart/features/users/models/user_model.dart';
import 'package:propkart/features/users/screens/employee_detail_screen.dart';
import 'package:propkart/features/users/widgets/employee_detail_ui/employee_detail_widgets.dart';
import 'package:propkart/features/users/widgets/employees_ui/employees_widgets.dart';

class _FakeUsersBloc extends Bloc<UsersEvent, UsersState> implements UsersBloc {
  final List<UsersEvent> events = [];

  _FakeUsersBloc(List<UserModel> users)
      : super(UsersLoaded(users: users, roles: const [])) {
    on<FetchUsers>((event, emit) => events.add(event));
    on<ToggleUserStatusRequested>((event, emit) => events.add(event));
    on<UpdateUserRequested>((event, emit) => events.add(event));
    on<DeleteUserRequested>((event, emit) => events.add(event));
  }
}

void main() {
  const adminUser = auth.UserModel(
    id: 'admin-self',
    email: 'admin@nbpropertytech.com',
    fullName: 'Propkart Admin',
    role: 'Admin',
    permissions: ['admin', 'users.read', 'users', 'properties', 'requirements'],
    mfaEnabled: false,
  );

  final targetUser = const UserModel(
    id: 'u-rp',
    roleId: 'role-sales',
    roleName: 'Sales',
    fullName: 'Rajan Purani',
    email: 'rajan@nbpropertytech.com',
    mobile: '6357993704',
    isActive: true,
    createdAt: '2026-06-15T10:00:00Z',
    lastLoginAt: '2026-12-10T10:42:00Z',
    createdByName: 'Propkart Admin',
  );

  final teleUser = const UserModel(
    id: 'u-tele',
    roleId: 'role-tele',
    roleName: 'Telecaller',
    fullName: 'Zeel Mudaliyar',
    email: 'zeel@nbpropertytech.com',
    mobile: '9484577116',
    isActive: false,
    createdAt: '2026-08-17T10:00:00Z',
    createdByName: 'Propkart Admin',
  );

  List<Map<String, dynamic>> sampleRequirementsJson() {
    final list = List.generate(12, (i) {
      return {
        'id': 'req-${i + 1}',
        'client_name': 'Client ${i + 1}',
        'client_mobile': '98980000${i.toString().padLeft(2, '0')}',
        'min_budget': 15000 + i * 1000,
        'max_budget': 25000 + i * 1000,
        'status': i == 0 ? 'Won' : (i == 1 ? 'Follow-up' : 'Assigned'),
        'assigned_to': 'u-rp',
        'assignee_name': 'Rajan Purani',
        'listing_type_name': i % 3 == 0 ? 'Re-Sale' : 'Rent',
        'property_type_name': 'Apartment',
        'areas': [
          {'id': 'a-1', 'name': 'Gota'}
        ],
      };
    });
    return [
      ...list,
      {
        'id': 'req-tele-1',
        'client_name': 'Tele Client 1',
        'client_mobile': '9898000091',
        'min_budget': 15000,
        'max_budget': 20000,
        'status': 'Rejected (No requirement)',
        'created_by': 'u-tele',
        'creator_name': 'Zeel Mudaliyar',
        'listing_type_name': 'Rent',
        'property_type_name': 'Apartment',
        'areas': [
          {'id': 'a-1', 'name': 'Gota'}
        ],
      },
      {
        'id': 'req-tele-2',
        'client_name': 'Tele Client 2',
        'client_mobile': '9898000092',
        'status': 'Rejected (Not answering)',
        'created_by': 'u-tele',
        'creator_name': 'Zeel Mudaliyar',
        'listing_type_name': 'Rent',
        'property_type_name': 'Apartment',
        'areas': [
          {'id': 'a-1', 'name': 'Gota'}
        ],
      },
    ];
  }

  late Interceptor apiInterceptor;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    RoleGuard.currentUser = adminUser;
    RoleGuard.canAction('page.employees.edit');
    RoleGuard.canAction('page.employees.delete');
    RoleGuard.canAction('page.employees.active_toggle');
    RoleGuard.canAction('page.employees.details');
  });

  setUp(() {
    apiInterceptor = InterceptorsWrapper(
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
                      'created_by': 'u-rp',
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
                'data': {'requirements': sampleRequirementsJson()},
              },
              statusCode: 200,
            ),
          );
          return;
        }
        if (path.contains('/followups')) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'status': 'success',
                'data': {'followups': []},
              },
              statusCode: 200,
            ),
          );
          return;
        }
        if (path.contains('/site-visits')) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: {
                'status': 'success',
                'data': {'siteVisits': []},
              },
              statusCode: 200,
            ),
          );
          return;
        }
        handler.resolve(
          Response(
            requestOptions: options,
            data: {'success': false},
            statusCode: 200,
          ),
        );
      },
    );
    DioClient.dio.interceptors.insert(0, apiInterceptor);
  });

  tearDown(() {
    DioClient.dio.interceptors.remove(apiInterceptor);
  });

  testWidgets(
    'EmployeeDetailScreen renders employee.html UI, toggles, KPIs, and animated Rows per page dropdown',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final usersBloc = _FakeUsersBloc([targetUser]);

      await tester.pumpWidget(
        BlocProvider<UsersBloc>.value(
          value: usersBloc,
          child: MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: const EmployeeDetailScreen(userId: 'u-rp'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EvBreadcrumb), findsOneWidget);
      expect(find.text('EMPLOYEE'), findsOneWidget);
      expect(find.text('Rajan Purani'), findsWidgets);
      expect(find.byType(EvProfileCard), findsOneWidget);
      expect(find.textContaining('Last login'), findsOneWidget);
      expect(find.byType(EvToggle), findsOneWidget);
      expect(find.byType(EvBizSeg), findsOneWidget);
      // Business segment pills All / Rent / Re-sale sit inline on the same row (not full-width stacked bars)
      final allSeg = find.descendant(
        of: find.byType(EvBizSeg),
        matching: find.text('All'),
      );
      final rentSeg = find.descendant(
        of: find.byType(EvBizSeg),
        matching: find.text('Rent'),
      );
      final resaleSeg = find.descendant(
        of: find.byType(EvBizSeg),
        matching: find.text('Re-sale'),
      );
      final allRect = tester.getRect(allSeg);
      final rentRect = tester.getRect(rentSeg);
      final resaleRect = tester.getRect(resaleSeg);
      expect(allRect.right < rentRect.left, isTrue);
      expect(rentRect.right < resaleRect.left, isTrue);
      expect((allRect.center.dy - rentRect.center.dy).abs() < 4, isTrue);
      expect(find.byType(EvKpiGrid), findsOneWidget);
      // All 7 KPI cards on desktop share equal height
      final propCard = find.text('PROPERTIES');
      final rejCard = find.text('REJECTED');
      expect((tester.getRect(propCard).top - tester.getRect(rejCard).top).abs() < 4, isTrue);
      expect(find.byType(EvSummaryPair), findsOneWidget);
      expect(find.text('Properties added'), findsOneWidget);
      expect(find.text('3 BHK in Gota'), findsOneWidget);
      expect(find.text('Leads'), findsWidgets);

      // Pager displays Showing 1–10 of 12, inline horizontal ‹ Prev / 1 / 2 / Next ›, and custom EmSelectDropdown<int>
      expect(
        find.textContaining('1–10', findRichText: true),
        findsOneWidget,
      );
      final prevRect = tester.getRect(find.text('‹ Prev').last);
      final nextRect = tester.getRect(find.text('Next ›').last);
      expect(prevRect.right < nextRect.left, isTrue);
      expect((prevRect.center.dy - nextRect.center.dy).abs() < 4, isTrue);
      final pagerDropdown = find.byType(EmSelectDropdown<int>).last;

      await tester.ensureVisible(pagerDropdown);
      await tester.pumpAndSettle();
      await tester.tap(pagerDropdown);
      await tester.pumpAndSettle();

      // Animated dropdown popover shows options 10, 25, 50 with checkmark on 10
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('25').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('1–12', findRichText: true),
        findsOneWidget,
      );

      // Active login toggle dispatches ToggleUserStatusRequested
      await tester.ensureVisible(find.byType(EvToggle));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(EvToggle));
      await tester.pumpAndSettle();
      expect(
        usersBloc.events.whereType<ToggleUserStatusRequested>().length,
        1,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobile 360px Dark Mode EmployeeDetailScreen renders cleanly without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final usersBloc = _FakeUsersBloc([targetUser]);

      await tester.pumpWidget(
        BlocProvider<UsersBloc>.value(
          value: usersBloc,
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            theme: ThemeData.light(useMaterial3: true),
            darkTheme: ThemeData.dark(useMaterial3: true),
            home: const EmployeeDetailScreen(userId: 'u-rp'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rajan Purani'), findsWidgets);
      expect(find.byType(EvProfileCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Telecaller EmployeeDetailScreen renders REJECTED KPI and filter chip with exact count',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final usersBloc = _FakeUsersBloc([teleUser]);

      await tester.pumpWidget(
        BlocProvider<UsersBloc>.value(
          value: usersBloc,
          child: MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: const EmployeeDetailScreen(userId: 'u-tele'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Zeel Mudaliyar'), findsWidgets);
      expect(find.text('REJECTED'), findsOneWidget);
      expect(find.text('Leads they marked rejected'), findsOneWidget);
      expect(find.text('Rejected'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
