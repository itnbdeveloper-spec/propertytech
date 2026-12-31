import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/theme/theme_manager.dart';
import 'package:propkart/features/notifications/screens/notifications_screen.dart';
import 'package:propkart/features/notifications/widgets/notifications_scope.dart';
import 'package:propkart/features/shell/widgets/top_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime(2026, 12, 8, 13, 0, 0);

  List<Map<String, dynamic>> sampleNotifications() => [
        {
          'id': 'n1',
          'title': 'New Meta lead: Priya Patel',
          'message': 'Looking for 3 BHK resale in Gota · ₹1.1 Cr',
          'type': 'lead_created',
          'route': '/requirements?openId=1',
          'is_read': false,
          'created_at': fixedNow
              .subtract(const Duration(minutes: 4))
              .toIso8601String(),
        },
        {
          'id': 'n2',
          'title': 'Overdue follow-up alert',
          'message': 'Callback scheduled for Vikram Desai at 12:30 PM',
          'type': 'due_followup',
          'route': '/requirements?openId=2',
          'is_read': false,
          'created_at': fixedNow
              .subtract(const Duration(hours: 2))
              .toIso8601String(),
        },
        {
          'id': 'n3',
          'title': 'Property added',
          'message': 'Sunrise Residency B-402 added to active inventory',
          'type': 'property_created',
          'route': '/properties/p1',
          'is_read': true,
          'created_at': fixedNow
              .subtract(const Duration(days: 1, hours: 1))
              .toIso8601String(),
        },
        {
          'id': 'n4',
          'title': 'Lead webhook sync error',
          'message': 'Housing.com webhook returned timeout once',
          'type': 'system_error',
          'route': '/campaign/connections',
          'is_read': true,
          'created_at': fixedNow
              .subtract(const Duration(days: 3))
              .toIso8601String(),
        },
      ];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeManager().setDarkMode(false);
  });

  group('NotificationsScreen', () {
    testWidgets(
      'renders KPI strip, categories, grouped sections, filters, and actions on desktop',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final markedIds = <String>[];
        var markAllCalls = 0;
        final deletedIds = <String>[];
        final routesVisited = <String>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NotificationsScreen(
                initialNotifications: sampleNotifications(),
                nowProvider: () => fixedNow,
                onMarkRead: (id) async => markedIds.add(id),
                onMarkAllRead: () async => markAllCalls++,
                onDelete: (id) async => deletedIds.add(id),
                onNavigateRoute: (route) => routesVisited.add(route),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Header and actions.
        expect(find.text('Notifications'), findsOneWidget);
        expect(find.text('Notification settings'), findsOneWidget);
        expect(find.text('Mark all as read'), findsOneWidget);

        // KPI labels and counts: 2 unread, 2 today, 2 leads+followups, 1 system.
        expect(find.text('Unread'), findsOneWidget);
        expect(find.text('Today'), findsOneWidget);
        expect(find.text('Leads & follow-ups'), findsOneWidget);
        expect(find.text('System alerts'), findsOneWidget);

        // Day headers & all 4 sample notifications visible.
        expect(find.text('TODAY'), findsOneWidget);
        expect(find.text('YESTERDAY'), findsOneWidget);
        expect(find.text('EARLIER'), findsOneWidget);
        expect(find.text('New Meta lead: Priya Patel'), findsOneWidget);
        expect(find.text('Overdue follow-up alert'), findsOneWidget);
        expect(find.text('Property added'), findsOneWidget);
        expect(find.text('Lead webhook sync error'), findsOneWidget);

        // Filter by Properties category.
        await tester.tap(find.text('Properties').first);
        await tester.pumpAndSettle();
        expect(find.text('Property added'), findsOneWidget);
        expect(find.text('New Meta lead: Priya Patel'), findsNothing);

        // Return to All and filter with Unread only.
        await tester.tap(find.text('All').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Unread only'));
        await tester.pumpAndSettle();
        expect(find.text('New Meta lead: Priya Patel'), findsOneWidget);
        expect(find.text('Overdue follow-up alert'), findsOneWidget);
        expect(find.text('Property added'), findsNothing);

        // Turn Unread only back off and filter by Search.
        await tester.tap(find.text('Unread only'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Housing.com');
        await tester.pumpAndSettle();
        expect(find.text('Lead webhook sync error'), findsOneWidget);
        expect(find.text('New Meta lead: Priya Patel'), findsNothing);

        // Clear search and test Time filter -> Yesterday.
        await tester.enterText(find.byType(TextField), '');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Any time'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Yesterday').last);
        await tester.pumpAndSettle();
        expect(find.text('Property added'), findsOneWidget);
        expect(find.text('New Meta lead: Priya Patel'), findsNothing);

        // Reset Time filter to Any time, mark one item as read, and mark all read.
        await tester.tap(find.text('Yesterday').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Any time').last);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Mark as read').first);
        await tester.pumpAndSettle();
        expect(markedIds, ['n1']);

        await tester.tap(find.text('Mark all as read'));
        await tester.pumpAndSettle();
        expect(markAllCalls, 1);

        // Dismiss first item and verify removal.
        await tester.tap(find.bySemanticsLabel('Dismiss notification').first);
        await tester.pumpAndSettle();
        expect(deletedIds, ['n1']);
        expect(find.text('New Meta lead: Priya Patel'), findsNothing);

        // Quick link & settings callbacks.
        await tester.tap(find.text('Notification settings'));
        await tester.tap(find.text('Unassigned leads'));
        expect(routesVisited, ['/settings', '/requirements']);
      },
    );

    testWidgets(
      'renders empty state cleanly, stacks on mobile without overflow, and supports dark mode',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: const Scaffold(
              body: NotificationsScreen(initialNotifications: []),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('No notifications here 🎉'), findsOneWidget);
        expect(find.text("Today's follow-ups"), findsOneWidget);
      },
    );

    testWidgets(
      'Header notification popover "View all notifications" navigates to /notifications and stays synced with NotificationsScope',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final items = sampleNotifications();
        final router = GoRouter(
          initialLocation: '/dashboard',
          routes: [
            ShellRoute(
              builder: (context, state, child) {
                return StatefulBuilder(
                  builder: (context, setState) {
                    final unread = items
                        .where((n) => n['is_read'] != true)
                        .length;
                    return NotificationsScope(
                      notifications: items,
                      unreadCount: unread,
                      isLoading: false,
                      hasMore: false,
                      onRefresh: () {},
                      onLoadMore: () {},
                      onMarkRead: (id) async {
                        setState(() {
                          for (final item in items) {
                            if (item['id'] == id) item['is_read'] = true;
                          }
                        });
                      },
                      onMarkAllRead: () async {
                        setState(() {
                          for (final item in items) {
                            item['is_read'] = true;
                          }
                        });
                      },
                      onDelete: (id) async {
                        setState(() {
                          items.removeWhere((item) => item['id'] == id);
                        });
                      },
                      onTapNotification: (_) {},
                      child: Scaffold(
                        body: Column(
                          children: [
                            ModernTopBar(
                              onToggleSidebar: () {},
                              unreadNotifications: unread,
                              notifications: items,
                              onViewAllNotifications: () =>
                                  context.go('/notifications'),
                              currentRoute: state.uri.toString(),
                            ),
                            Expanded(child: child),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              routes: [
                GoRoute(
                  path: '/dashboard',
                  builder: (context, state) =>
                      const Center(child: Text('Dashboard Content')),
                ),
                GoRoute(
                  path: '/notifications',
                  builder: (context, state) => const NotificationsScreen(),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Dashboard Content'), findsOneWidget);

        // Open header notifications popover.
        await tester.tap(find.byTooltip('Notifications'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('View all notifications'), findsOneWidget);

        // Tap "View all notifications" -> navigates to /notifications.
        await tester.tap(find.text('View all notifications'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(NotificationsScreen), findsOneWidget);
        expect(find.text('New Meta lead: Priya Patel'), findsOneWidget);
        expect(find.text('View all notifications'), findsNothing);

        // Marking all read on NotificationsScreen updates unread badge in top bar.
        await tester.tap(find.text('Mark all as read'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Mark as read'), findsNothing);
      },
    );
  });
}
