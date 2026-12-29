import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:salomat/core/route_service.dart';
import 'package:salomat/core/theme.dart';
import 'package:salomat/localization/strings.dart';
import 'package:salomat/widgets/route_planner_card.dart';

void main() {
  testWidgets('shows route estimate and changes selected travel mode',
      (tester) async {
    Strings.language.value = 'en';
    addTearDown(() => Strings.language.value = 'uz');
    var selectedMode = TravelMode.car;
    var started = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: RoutePlannerCard(
              destinationName: 'Care center',
              mode: selectedMode,
              route: const RoutePlan(
                points: [LatLng(41.3, 69.2), LatLng(41.31, 69.21)],
                distanceKm: 2.4,
                durationSeconds: 960,
              ),
              loading: false,
              onModeChanged: (mode) => setState(() => selectedMode = mode),
              onStart: () => started = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('~16 min'), findsOneWidget);
    expect(find.text('2.4 km'), findsOneWidget);
    expect(find.text('Start navigation'), findsOneWidget);
    await tester.tap(find.text('Walking'));
    await tester.pumpAndSettle();
    expect(selectedMode, TravelMode.walking);

    await tester.tap(find.text('Start navigation'));
    expect(started, isTrue);
  });

  testWidgets('keeps start navigation available without an estimate',
      (tester) async {
    Strings.language.value = 'en';
    addTearDown(() => Strings.language.value = 'uz');
    var started = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: RoutePlannerCard(
            destinationName: 'Care center',
            mode: TravelMode.walking,
            route: null,
            loading: false,
            onModeChanged: (_) {},
            onStart: () => started = true,
          ),
        ),
      ),
    );

    expect(
        find.text(
            'Estimated time is unavailable. You can still start navigation.'),
        findsOneWidget);
    await tester.tap(find.text('Start navigation'));
    expect(started, isTrue);
  });
}
