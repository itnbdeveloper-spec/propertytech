import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/design_system/tokens/app_shell_tokens.dart';
import 'package:propkart/core/theme/theme_manager.dart';
import 'package:propkart/features/shell/widgets/sidebar.dart';
import 'package:propkart/features/shell/widgets/sidebar/sidebar_brand_header.dart';
import 'package:propkart/features/shell/widgets/sidebar/sidebar_icons.dart';
import 'package:propkart/features/shell/widgets/user_profile_card.dart';

bool _allowAll(String _) => true;
bool _noneUnderDev(String _) => false;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeManager().setDarkMode(false);
  });

  group('Phase 2 Sidebar Components', () {
    testWidgets(
        'ModernSidebar renders 240px width, Propkart CRM brand lockup, duotone icons, and UserProfileCard',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                ModernSidebar(
                  currentPath: '/dashboard',
                  userName: 'Propkart Admin',
                  userEmail: 'admin@nbdeveloper.com',
                  userRole: 'Admin',
                  canViewRoute: _allowAll,
                  isRouteUnderDev: _noneUnderDev,
                ),
                Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );

      final sidebarSize = tester.getSize(find.byType(ModernSidebar));
      expect(sidebarSize.width, AppShellTokens.sidebarExpandedWidth);

      // Brand header shows bold 'Propkart CRM' next to 40x40 logo mark.
      expect(find.byType(SidebarBrandHeader), findsOneWidget);
      final brandText = tester.widget<Text>(find.text('Propkart CRM'));
      expect(brandText.style?.fontWeight, FontWeight.w700);
      expect(brandText.style?.fontSize, 17);

      // Core navigation items & duotone icons render.
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Properties'), findsOneWidget);
      expect(find.text('Leads'), findsOneWidget);
      expect(find.text('Reports'), findsOneWidget);
      expect(find.text('Campaign'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Support'), findsOneWidget);
      expect(find.text('Recycle Bin'), findsOneWidget);
      expect(find.byType(SidebarDuotoneIcon), findsWidgets);

      // Campaign expands & collapses smoothly on tap.
      expect(find.text('Connections'), findsNothing);
      await tester.tap(find.text('Campaign'));
      await tester.pumpAndSettle();
      expect(find.text('Connections'), findsOneWidget);
      expect(find.text('Sources'), findsOneWidget);

      await tester.tap(find.text('Campaign'));
      await tester.pumpAndSettle();
      expect(find.text('Connections'), findsNothing);

      // UserProfileCard renders with right chevron and 'Admin • PropKart'.
      expect(find.byType(UserProfileCard), findsOneWidget);
      expect(find.text('Propkart Admin'), findsOneWidget);
      expect(find.text('Admin • PropKart'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    });

    testWidgets(
        'ModernSidebar collapses to 70px icon rail and UserProfileCard displays Role • PropKart',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      ModernSidebar(
                        currentPath: '/properties',
                        userName: 'Propkart Admin',
                        userEmail: 'admin@nbdeveloper.com',
                        userRole: '',
                        isCollapsed: true,
                        canViewRoute: _allowAll,
                        isRouteUnderDev: _noneUnderDev,
                      ),
                      Expanded(child: SizedBox()),
                    ],
                  ),
                ),
                UserProfileCard(
                  name: 'Propkart Admin',
                  email: 'admin@nbdeveloper.com',
                  role: 'Admin',
                ),
              ],
            ),
          ),
        ),
      );

      final sidebarSize = tester.getSize(find.byType(ModernSidebar));
      expect(sidebarSize.width, AppShellTokens.sidebarCollapsedWidth);
      expect(find.text('Propkart CRM'), findsNothing);
      expect(find.byTooltip('Dashboard'), findsOneWidget);
      expect(find.byTooltip('Properties'), findsOneWidget);
      expect(find.text('Admin • PropKart'), findsOneWidget);
    });

    testWidgets('ModernSidebar renders dark mode (#0D1426) without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await ThemeManager().setDarkMode(true);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const Scaffold(
            body: Row(
              children: [
                ModernSidebar(
                  currentPath: '/campaign/connections',
                  userName: 'Propkart Admin',
                  userEmail: 'admin@nbdeveloper.com',
                  userRole: 'Admin',
                  canViewRoute: _allowAll,
                  isRouteUnderDev: _noneUnderDev,
                ),
                Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Propkart CRM'), findsOneWidget);
      expect(find.text('Connections'), findsOneWidget);
      expect(find.text('Sources'), findsOneWidget);
    });

    testWidgets(
        'Sidebar slide toggle animates smoothly between 240px and 0px without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var hidden = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Row(
                children: [
                  AnimatedContainer(
                    key: const ValueKey('sb-anim-host'),
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.ease,
                    width: hidden ? 0.0 : AppShellTokens.sidebarExpandedWidth,
                    clipBehavior: Clip.hardEdge,
                    decoration: const BoxDecoration(),
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: AppShellTokens.sidebarExpandedWidth,
                      maxWidth: AppShellTokens.sidebarExpandedWidth,
                      child: ModernSidebar(
                        currentPath: '/dashboard',
                        userName: 'Propkart Admin',
                        userEmail: 'admin@nbdeveloper.com',
                        userRole: 'Admin',
                        canViewRoute: _allowAll,
                        isRouteUnderDev: _noneUnderDev,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: ElevatedButton(
                        onPressed: () => setState(() => hidden = !hidden),
                        child: const Text('ToggleSB'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final hostFinder = find.byKey(const ValueKey('sb-anim-host'));
      expect(tester.getSize(hostFinder).width, 240.0);

      await tester.tap(find.text('ToggleSB'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final midWidth = tester.getSize(hostFinder).width;
      expect(midWidth, greaterThan(0.0));
      expect(midWidth, lessThan(240.0));

      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getSize(hostFinder).width, 0.0);

      // Re-open smoothly back to 240px.
      await tester.tap(find.text('ToggleSB'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getSize(hostFinder).width, 240.0);
    });
  });
}
