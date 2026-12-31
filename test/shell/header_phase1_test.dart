import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/design_system/tokens/app_shell_tokens.dart';
import 'package:propkart/core/theme/theme_manager.dart';
import 'package:propkart/features/search/widgets/ai_search_field.dart';
import 'package:propkart/features/search/widgets/ai_search_panel.dart';
import 'package:propkart/features/shell/widgets/header/account_menu_button.dart';
import 'package:propkart/features/shell/widgets/header/create_action_menu.dart';
import 'package:propkart/features/shell/widgets/header/header_icon_badge_button.dart';
import 'package:propkart/features/shell/widgets/header/keyboard_shortcuts_dialog.dart';
import 'package:propkart/features/shell/widgets/header/notifications_popover.dart';
import 'package:propkart/features/shell/widgets/header/sidebar_toggle_button.dart';
import 'package:propkart/features/shell/widgets/top_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeManager().setDarkMode(false);
  });

  Future<void> setDesktopViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Phase 1 Header Components', () {
    testWidgets('SidebarToggleButton flips tooltip and highlight when collapsed',
        (tester) async {
      var toggles = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SidebarToggleButton(
              isCollapsed: false,
              onPressed: () => toggles++,
            ),
          ),
        ),
      );

      expect(find.byTooltip('Hide sidebar'), findsOneWidget);
      await tester.tap(find.byTooltip('Hide sidebar'));
      expect(toggles, 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SidebarToggleButton(
              isCollapsed: true,
              onPressed: () => toggles++,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byTooltip('Show sidebar'), findsOneWidget);
    });

    testWidgets('AiSearchField toggles hint, clear button, keycap, and submit',
        (tester) async {
      await setDesktopViewport(tester);
      final controller = TextEditingController();
      final focusNode = FocusNode();
      String? submitted;
      var cleared = false;
      var opened = false;

      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 760,
              child: AiSearchField(
                controller: controller,
                focusNode: focusNode,
                onSubmitted: (v) => submitted = v,
                onClear: () {
                  cleared = true;
                  controller.clear();
                },
                onOpened: () => opened = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('AI Search'), findsOneWidget);
      expect(find.byTooltip('Ask AI'), findsOneWidget);
      expect(find.byTooltip('Clear search'), findsNothing);

      // Tapping Ask AI while empty opens/focuses search.
      await tester.tap(find.byTooltip('Ask AI'));
      await tester.pump();
      expect(opened, isTrue);

      // Entering text shows Clear button and submits query.
      controller.text = '2 BHK Gota';
      await tester.pump();
      expect(find.byTooltip('Clear search'), findsOneWidget);

      await tester.tap(find.byTooltip('Ask AI'));
      await tester.pump();
      expect(submitted, '2 BHK Gota');

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(cleared, isTrue);
      expect(controller.text, isEmpty);
    });

    testWidgets('HeaderIconBadgeButton renders count and clamps 99+',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                HeaderIconBadgeButton(
                  icon: Icons.notifications_none_rounded,
                  tooltip: 'Notifications',
                  badgeCount: 3,
                  animateBellOnUnread: true,
                  onPressed: () {},
                ),
                HeaderIconBadgeButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  tooltip: 'Messages',
                  badgeCount: 142,
                  badgeColor: AppShellTokens.badgeGreen,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('3'), findsOneWidget);
      expect(find.text('99+'), findsOneWidget);
    });

    testWidgets(
        'HeaderIconBadgeButton re-triggers bellRing animation on navigationKey change',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeaderIconBadgeButton(
              icon: Icons.notifications_none_rounded,
              tooltip: 'Notifications',
              badgeCount: 3,
              animateBellOnUnread: true,
              navigationKey: '/',
              onPressed: () {},
            ),
          ),
        ),
      );

      final bellTransformFinder = find.descendant(
        of: find.byType(HeaderIconBadgeButton),
        matching: find.byWidgetPredicate(
          (w) => w is Transform && w.alignment == const Alignment(0, -0.8),
        ),
      );

      // Let initial 2-ring sequence complete (900ms delay + 2 * 1100ms).
      await tester.pump(const Duration(milliseconds: 3300));
      final restingMatrix = tester.widget<Transform>(bellTransformFinder).transform;
      expect(restingMatrix, Matrix4.identity());

      // Navigating to another route re-arms the 900ms delay + ring rotation.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeaderIconBadgeButton(
              icon: Icons.notifications_none_rounded,
              tooltip: 'Notifications',
              badgeCount: 3,
              animateBellOnUnread: true,
              navigationKey: '/properties',
              onPressed: () {},
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 165)); // 15% peak (+14deg)
      final activeMatrix = tester.widget<Transform>(bellTransformFinder).transform;
      expect(activeMatrix, isNot(Matrix4.identity()));

      // Settles cleanly after both iterations complete.
      await tester.pump(const Duration(milliseconds: 2400));
      final settledMatrix = tester.widget<Transform>(bellTransformFinder).transform;
      expect(settledMatrix.getRotation(), Matrix4.identity().getRotation());
    });

    testWidgets(
        'ModernTopBar coordinates Create & Account menus, dark switch, and shortcuts',
        (tester) async {
      await setDesktopViewport(tester);
      final controller = TextEditingController();
      final focusNode = FocusNode();
      var toggledSidebar = 0;
      var notifTapped = 0;
      var msgTapped = 0;
      var loggedOut = 0;
      var searchOpened = 0;

      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ModernTopBar(
              onToggleSidebar: () => toggledSidebar++,
              onNotificationsTap: () => notifTapped++,
              onMessagesTap: () => msgTapped++,
              onLogout: () => loggedOut++,
              onSearchOpened: () => searchOpened++,
              unreadNotifications: 3,
              unreadMessages: 2,
              userName: 'Propkart Admin',
              userRole: 'Admin',
              userEmail: 'admin@nbdeveloper.com',
              canAction: (_) => true,
              searchController: controller,
              searchFocusNode: focusNode,
            ),
          ),
        ),
      );

      // Height is 64px on desktop.
      final topBarSize = tester.getSize(find.byType(ModernTopBar));
      expect(topBarSize.height, AppShellTokens.topBarHeight);

      // Sidebar toggle + Notifications + Messages callbacks.
      await tester.tap(find.byTooltip('Hide sidebar'));
      await tester.tap(find.byTooltip('Notifications'));
      await tester.tap(find.byTooltip('Messages'));
      await tester.pump();
      expect(toggledSidebar, 1);
      expect(notifTapped, 1);
      expect(msgTapped, 1);

      // Create menu opens 3 items.
      await tester.tap(find.byType(CreateActionMenu));
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('New lead'), findsOneWidget);
      expect(find.text('Add property'), findsOneWidget);
      expect(find.text('Schedule site visit'), findsOneWidget);

      // Opening Account menu closes Create menu (mutual exclusion).
      await tester.tap(find.byType(AccountMenuButton));
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('New lead'), findsNothing);
      expect(find.text('admin@nbdeveloper.com'), findsOneWidget);
      expect(find.text('APPEARANCE'), findsOneWidget);
      expect(find.text('Dark mode'), findsOneWidget);
      expect(find.text('Keyboard shortcuts'), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);

      // Dark mode toggle updates ThemeManager.
      expect(ThemeManager().isDarkMode, isFalse);
      await tester.tap(find.text('Dark mode'));
      await tester.pump();
      expect(ThemeManager().isDarkMode, isTrue);

      // Keyboard shortcuts menu item opens dialog.
      await tester.tap(find.text('Keyboard shortcuts'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(KeyboardShortcutsDialog), findsOneWidget);
      expect(find.text('Open AI search'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pump(const Duration(milliseconds: 200));

      // Re-open Account menu and tap Log out.
      await tester.tap(find.byType(AccountMenuButton));
      await tester.pump(const Duration(milliseconds: 220));
      await tester.tap(find.text('Log out'));
      await tester.pump(const Duration(milliseconds: 220));
      expect(loggedOut, 1);

      // Global Ctrl+K shortcut focuses search and triggers onSearchOpened.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(searchOpened, greaterThanOrEqualTo(1));
    });

    testWidgets(
        'ModernTopBar caps AI Search at 760px and opens Notifications popover with tabs',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now().toIso8601String();
      final yesterday =
          DateTime.now().subtract(const Duration(days: 1)).toIso8601String();
      var markAllCalled = 0;
      String? markedId;
      dynamic tappedNotif;

      final items = <Map<String, dynamic>>[
        {
          'id': 'n1',
          'type': 'new_lead',
          'title': 'New lead from Housing',
          'message': 'Bharat bhatia is looking for a 2 BHK in Gota',
          'created_at': now,
          'is_read': false,
        },
        {
          'id': 'n2',
          'type': 'system',
          'title': '491 leads could not be mapped',
          'message': 'Fix locality data to improve area insights',
          'created_at': yesterday,
          'is_read': true,
        },
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ModernTopBar(
              onToggleSidebar: () {},
              unreadNotifications: 1,
              unreadMessages: 2,
              userName: 'Propkart Admin',
              userRole: 'Admin',
              userEmail: 'admin@nbdeveloper.com',
              canAction: (_) => true,
              notifications: items,
              onMarkAllNotificationsRead: () => markAllCalled++,
              onMarkNotificationRead: (id) => markedId = id,
              onNotificationTap: (n) => tappedNotif = n,
            ),
          ),
        ),
      );

      // AI Search caps at 760px on 1440px screens.
      final searchSize = tester.getSize(find.byType(AiSearchField));
      expect(searchSize.width, lessThanOrEqualTo(760.0));

      // Bell opens NotificationsActionMenu popover.
      await tester.tap(find.byType(NotificationsActionMenu));
      await tester.pump(const Duration(milliseconds: 220));

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('1 new'), findsOneWidget);
      expect(find.text('Mark all as read'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('YESTERDAY'), findsOneWidget);
      expect(find.text('New lead from Housing'), findsOneWidget);
      expect(find.text('491 leads could not be mapped'), findsOneWidget);

      // Filtering to Unread hides read item.
      await tester.tap(find.text('Unread'));
      await tester.pump();
      expect(find.text('New lead from Housing'), findsOneWidget);
      expect(find.text('491 leads could not be mapped'), findsNothing);

      // Filtering to System shows System item.
      await tester.tap(find.text('System'));
      await tester.pump();
      expect(find.text('New lead from Housing'), findsNothing);
      expect(find.text('491 leads could not be mapped'), findsOneWidget);

      // Back to All -> tap Mark as read + Mark all as read.
      await tester.tap(find.text('All'));
      await tester.pump();
      await tester.tap(find.text('Mark as read'));
      await tester.pump();
      expect(markedId, 'n1');

      await tester.tap(find.text('Mark all as read'));
      await tester.pump();
      expect(markAllCalled, 1);

      // Tapping Open triggers onNotificationTap and closes popover.
      await tester.tap(find.text('Open'));
      await tester.pump(const Duration(milliseconds: 220));
      expect(tappedNotif, isNotNull);
    });

    testWidgets(
        'Notifications popover shows empty state when notifications are empty',
        (tester) async {
      await setDesktopViewport(tester);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ModernTopBar(
              onToggleSidebar: () {},
              unreadNotifications: 0,
              unreadMessages: 0,
              userName: 'Propkart Admin',
              userRole: 'Admin',
              canAction: (_) => true,
              notifications: const [],
            ),
          ),
        ),
      );

      await tester.tap(find.byType(NotificationsActionMenu));
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('You’re all caught up 🎉'), findsOneWidget);
    });

    testWidgets(
        'ModernTopBar renders dark mode desktop without overflow and supports < 600px mobile search',
        (tester) async {
      // Desktop dark mode render check.
      await setDesktopViewport(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: ModernTopBar(
              onToggleSidebar: () {},
              unreadNotifications: 2,
              unreadMessages: 1,
              userName: 'Propkart Admin',
              userRole: 'Admin',
              canAction: (_) => true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ModernTopBar), findsOneWidget);

      // Mobile (< 600px) compact 56px header + expandable search.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ModernTopBar(
              onToggleSidebar: () {},
              unreadNotifications: 1,
              unreadMessages: 1,
              userName: 'Propkart Admin',
              userRole: 'Admin',
              canAction: (_) => true,
              searchController: controller,
              searchFocusNode: focusNode,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.getSize(find.byType(ModernTopBar)).height,
        AppShellTokens.mobileTopBarHeight,
      );
      expect(find.byTooltip('AI Search'), findsOneWidget);
      await tester.tap(find.byTooltip('AI Search'));
      await tester.pump();

      expect(find.byType(AiSearchField), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(find.byTooltip('AI Search'), findsOneWidget);
    });

    testWidgets(
        'AiSearchField hides label & keycap <= 900px and AiSearchPanel renders thinking shimmer + footer',
        (tester) async {
      tester.view.physicalSize = const Size(820, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ModernTopBar(
              onToggleSidebar: () {},
              currentRoute: '/leads',
              unreadNotifications: 2,
              userName: 'Propkart Admin',
              userRole: 'Admin',
              canAction: (_) => true,
            ),
          ),
        ),
      );
      await tester.pump();

      // <= 900px hides "AI Search" chip text & "Ctrl K" matching @media(max-width:900px).
      expect(find.byType(AiSearchField), findsOneWidget);
      expect(find.text('AI Search'), findsNothing);
      expect(find.text('Ctrl K'), findsNothing);

      // AiSearchPanel displays AI thinking card + footer.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AiSearchPanel(
              query: '2 bhk gota',
              loading: true,
              resultsMode: true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('PropKart AI is thinking…'), findsOneWidget);
      expect(find.text('Searching…'), findsOneWidget);
      expect(find.text('✦ Answers use live dashboard data'), findsOneWidget);
    });
  });
}
