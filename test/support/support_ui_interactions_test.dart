import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:propkart/features/support/widgets/support_ui/support_widgets.dart';

void main() {
  testWidgets('SuDropdown opens animated popover below trigger, searches >8 items, and selects item', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var selectedPage = 'Dashboard';
    final pages = const [
      'Dashboard',
      'Properties',
      'Leads',
      'Employees',
      'Reports',
      'Campaign',
      'Lead Allocation',
      'Library',
      'Settings',
      'Support',
      'Recycle Bin',
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: StatefulBuilder(
              builder: (context, setState) {
                return SuDropdown<String>(
                  value: selectedPage,
                  options: pages.map((p) => SuDropdownOption(value: p, label: p)).toList(),
                  onChanged: (v) => setState(() => selectedPage = v),
                );
              },
            ),
          ),
        ),
      ),
    );

    final triggerRect = tester.getRect(find.text('Dashboard'));
    await tester.tap(find.text('Dashboard'));
    await tester.pumpAndSettle();

    // Long list (>8 options) displays search box (.pkd-q) and opens below trigger
    expect(find.byType(TextField), findsOneWidget);
    final optionRect = tester.getRect(find.text('Recycle Bin'));
    expect(optionRect.top, greaterThan(triggerRect.bottom));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Recycle');
    await tester.pumpAndSettle();
    expect(find.text('Recycle Bin'), findsOneWidget);
    expect(find.text('Employees'), findsNothing);

    await tester.tap(find.text('Recycle Bin'));
    await tester.pumpAndSettle();
    expect(selectedPage, 'Recycle Bin');
    expect(find.text('Recycle Bin'), findsOneWidget);
  });

  testWidgets('SuFaqSection renders Quick answers with dividers and toggles answer visibility', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: SuFaqSection(),
          ),
        ),
      ),
    );

    expect(find.text('Quick answers'), findsOneWidget);
    expect(find.text('How do I give a salesperson more leads?'), findsOneWidget);
    expect(find.text('A teammate can’t log in'), findsOneWidget);
    expect(find.text('How do I restore a deleted property?'), findsOneWidget);
    expect(find.text('Why do some leads show “Other area”?'), findsOneWidget);

    // Expand first FAQ item
    await tester.tap(find.text('How do I give a salesperson more leads?'));
    await tester.pumpAndSettle();
    expect(
      find.text('Go to Lead Allocation → Configure and raise their share, or assign leads by hand from the Leads page.'),
      findsOneWidget,
    );

    // Collapse first FAQ item again
    await tester.tap(find.text('How do I give a salesperson more leads?'));
    await tester.pumpAndSettle();
    final crossFade = tester.widget<AnimatedCrossFade>(find.byType(AnimatedCrossFade).first);
    expect(crossFade.crossFadeState, CrossFadeState.showFirst);
  });
}
