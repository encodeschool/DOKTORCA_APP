import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salomat/widgets/glass_bottom_bar.dart';

void main() {
  testWidgets('shows destination labels and reports the selected tab',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var selectedIndex = -1;
    const destinations = [
      NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
      NavigationDestination(
          icon: Icon(Icons.medical_services), label: 'Doctors'),
      NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Visits'),
      NavigationDestination(icon: Icon(Icons.favorite), label: 'Health'),
      NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: const SizedBox.expand(key: ValueKey('body-marker')),
          bottomNavigationBar: GlassBottomBar(
            selectedIndex: 0,
            onDestinationSelected: (index) => selectedIndex = index,
            destinations: destinations,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final dockRect =
        tester.getRect(find.byKey(const ValueKey('glass-bottom-bar')));
    final bodyRect = tester.getRect(find.byKey(const ValueKey('body-marker')));
    expect(dockRect.top, greaterThan(844 * 0.75));
    expect(dockRect.bottom, lessThanOrEqualTo(844 - 8));
    expect(bodyRect.height, greaterThan(844 * 0.5));

    for (final label in ['Home', 'Doctors', 'Visits', 'Health', 'Profile']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('Health'));
    await tester.pumpAndSettle();
    expect(selectedIndex, 3);
    expect(tester.takeException(), isNull);
  });
}
