import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/security/role_guard.dart';
import 'package:propkart/features/auth/bloc/auth_bloc.dart';
import 'package:propkart/features/auth/models/user_model.dart';
import 'package:propkart/features/campaign/bloc/campaign_connections_bloc.dart';
import 'package:propkart/features/campaign/models/campaign_connection_model.dart';
import 'package:propkart/features/campaign/screens/sources_screen.dart';
import 'package:propkart/features/campaign/services/campaign_connections_service.dart';
import 'package:propkart/features/campaign/services/portal_integrations_service.dart';
import 'package:propkart/features/campaign/widgets/sources_widgets.dart';

class _FakeAuthBloc extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _FakeAuthBloc(UserModel user) : super(Authenticated(user: user));
}

class _FakeConnectionsService extends CampaignConnectionsService {
  List<CampaignConnectionModel> items;
  String? syncedId;
  String? deletedId;
  (String, bool)? toggled;

  _FakeConnectionsService(this.items);

  @override
  Future<List<CampaignConnectionModel>> getConnections() async => List.of(items);

  @override
  Future<Map<String, dynamic>> syncConnection(String id) async {
    syncedId = id;
    return {'success': true};
  }

  @override
  Future<CampaignConnectionModel> toggleConnection(String id, bool isActive) async {
    toggled = (id, isActive);
    items = items
        .map((c) => c.id == id ? c.copyWith(isActive: isActive) : c)
        .toList();
    return items.firstWhere((c) => c.id == id);
  }

  @override
  Future<void> deleteConnection(String id) async {
    deletedId = id;
    items = items.where((c) => c.id != id).toList();
  }
}

class _FakePortalsService extends PortalIntegrationsService {
  @override
  Future<List<Map<String, dynamic>>> listCached() async => [];

  @override
  Future<List<Map<String, dynamic>>> list() async => [];
}

class _FakeConnectionsBloc
    extends Bloc<CampaignConnectionsEvent, CampaignConnectionsState>
    implements CampaignConnectionsBloc {
  final _FakeConnectionsService fakeService;

  _FakeConnectionsBloc(this.fakeService)
      : super(
          CampaignConnectionsState(
            status: CampaignConnectionsStatus.success,
            connections: fakeService.items,
          ),
        ) {
    on<FetchCampaignConnectionsEvent>((event, emit) async {
      final rows = await fakeService.getConnections();
      emit(
        CampaignConnectionsState(
          status: CampaignConnectionsStatus.success,
          connections: rows,
        ),
      );
    });
  }
}

Widget _wrapSourcesTest({
  required _FakeAuthBloc authBloc,
  required _FakeConnectionsBloc connBloc,
  required _FakeConnectionsService connService,
  required _FakePortalsService portalsService,
  required List<String> navigatedRoutes,
  ThemeMode themeMode = ThemeMode.light,
}) {
  final router = GoRouter(
    initialLocation: '/campaign/sources',
    routes: [
      GoRoute(
        path: '/campaign/sources',
        builder: (context, state) => SourcesScreen(
          connectionsService: connService,
          portalsService: portalsService,
        ),
      ),
      GoRoute(
        path: '/campaign/connections',
        builder: (context, state) {
          navigatedRoutes.add('/campaign/connections');
          return const Scaffold(body: Text('Connections Route'));
        },
      ),
      GoRoute(
        path: '/campaign/meta',
        builder: (context, state) {
          navigatedRoutes.add('/campaign/meta');
          return const Scaffold(body: Text('Meta Route'));
        },
      ),
      GoRoute(
        path: '/campaign/housing',
        builder: (context, state) {
          navigatedRoutes.add('/campaign/housing');
          return const Scaffold(body: Text('Housing Route'));
        },
      ),
      GoRoute(
        path: '/requirements',
        builder: (context, state) {
          navigatedRoutes.add('/requirements');
          return const Scaffold(body: Text('Requirements Route'));
        },
      ),
    ],
  );

  return MultiBlocProvider(
    providers: [
      BlocProvider<AuthBloc>.value(value: authBloc),
      BlocProvider<CampaignConnectionsBloc>.value(value: connBloc),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      themeMode: themeMode,
      theme: ThemeData.light(useMaterial3: true),
      darkTheme: ThemeData.dark(useMaterial3: true),
    ),
  );
}

void main() {
  const adminUser = UserModel(
    id: 'admin-1',
    email: 'admin@propkart.test',
    fullName: 'Propkart Admin',
    role: 'Admin',
    permissions: ['admin', 'campaigns', 'leads', 'requirements'],
    mfaEnabled: false,
  );

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    RoleGuard.currentUser = adminUser;
    RoleGuard.canViewPage('Admin', '/campaign/sources');
  });

  List<CampaignConnectionModel> sampleConnections() => [
        CampaignConnectionModel(
          id: 'conn-meta',
          providerType: 'META',
          displayName: 'Meta',
          status: 'CONNECTED',
          isActive: true,
        ),
        CampaignConnectionModel(
          id: 'conn-housing',
          providerType: 'HOUSING',
          displayName: 'Housing',
          status: 'CONNECTED',
          isActive: true,
        ),
      ];

  testWidgets(
    'Desktop renders sources.html UI, supports search/filter, sync/pause/delete menu actions, and Add more sources cards',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeConnectionsService(sampleConnections());
      final portals = _FakePortalsService();
      final authBloc = _FakeAuthBloc(adminUser);
      final connBloc = _FakeConnectionsBloc(service);
      final routes = <String>[];

      await tester.pumpWidget(
        _wrapSourcesTest(
          authBloc: authBloc,
          connBloc: connBloc,
          connService: service,
          portalsService: portals,
          navigatedRoutes: routes,
        ),
      );
      await tester.pumpAndSettle();

      // Header & controls
      expect(find.text('Sources'), findsOneWidget);
      expect(
        find.text(
          'Every campaign added to your workspace. Open a source to see its leads.',
        ),
        findsOneWidget,
      );
      expect(find.text('Manage connections'), findsOneWidget);
      expect(find.text('2 sources'), findsOneWidget);
      expect(find.byType(SourcesFilterSegment), findsNothing);

      // Table columns & rows
      expect(find.text('SOURCE'), findsOneWidget);
      expect(find.text('STATUS'), findsOneWidget);
      expect(find.text('TYPE'), findsOneWidget);
      expect(find.text('ACTIONS'), findsOneWidget);
      expect(find.text('Meta'), findsOneWidget);
      expect(find.text('Listening'), findsOneWidget);
      expect(find.text('Housing'), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Open campaign leads'), findsNWidgets(2));

      // Add more sources section
      expect(find.text('Add more sources'), findsOneWidget);
      expect(find.text('99acres'), findsOneWidget);
      expect(find.text('MagicBricks'), findsOneWidget);
      expect(find.text('NoBroker'), findsOneWidget);
      expect(find.text('Webhook'), findsWidgets);
      expect(find.text('Manual'), findsOneWidget);
      expect(find.byType(SourcesAddCard), findsNWidgets(5));

      // Search filtering & empty state
      await tester.enterText(find.byType(TextField), 'Meta');
      await tester.pumpAndSettle();
      expect(
        find.text('Meta Ads lead forms (Facebook & Instagram)'),
        findsOneWidget,
      );
      expect(find.text('Housing'), findsNothing);

      await tester.enterText(find.byType(TextField), 'unknown-source');
      await tester.pumpAndSettle();
      expect(find.text('No sources here'), findsOneWidget);
      expect(find.text('Try another filter.'), findsOneWidget);

      // Clear search
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();

      // Overflow menu does not contain Pause source / Resume source
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pumpAndSettle();
      expect(find.text('Open settings'), findsOneWidget);
      expect(find.text('Sync now'), findsOneWidget);
      expect(find.text('Pause source'), findsNothing);
      expect(find.text('Resume source'), findsNothing);
      expect(find.text('Delete campaign'), findsOneWidget);
      await tester.tap(find.text('Sync now'));
      await tester.pumpAndSettle();
      expect(service.syncedId, 'conn-meta');
      expect(find.text('Synced Meta just now'), findsOneWidget);

      // Overflow menu -> Delete campaign dialog
      await tester.tap(find.byIcon(Icons.more_vert_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete campaign'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Housing campaign?'), findsOneWidget);

      await tester.tap(find.text('Delete campaign'));
      await tester.pumpAndSettle();
      expect(service.deletedId, 'conn-housing');
      expect(find.text('Housing campaign deleted'), findsOneWidget);
      expect(find.text('1 source'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobile 360px Dark Mode renders cleanly without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeConnectionsService(sampleConnections());
      final portals = _FakePortalsService();
      final authBloc = _FakeAuthBloc(adminUser);
      final connBloc = _FakeConnectionsBloc(service);

      await tester.pumpWidget(
        _wrapSourcesTest(
          authBloc: authBloc,
          connBloc: connBloc,
          connService: service,
          portalsService: portals,
          navigatedRoutes: [],
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Meta'), findsOneWidget);
      expect(find.text('Housing'), findsOneWidget);
      expect(find.byType(SourcesAddCard), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    },
  );
}
