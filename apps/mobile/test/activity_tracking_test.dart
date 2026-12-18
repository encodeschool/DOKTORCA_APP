import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:salomat/features/health/activity_tracking.dart';

void main() {
  test('offers installation when Health Connect is unavailable', () async {
    final health = _UnavailableHealth();
    final tracking = ActivityTrackingService(health: health);

    expect(await tracking.connect(),
        ActivityConnectResult.healthConnectUnavailable);
    expect(health.configureRequested, isFalse);

    await tracking.installHealthConnect();
    expect(health.installRequested, isTrue);
  });

  group('StepGoalPlanner', () {
    test('uses a gentle default when no baseline is available', () {
      expect(StepGoalPlanner.goalFromDailyAverage(0), 4000);
      expect(StepGoalPlanner.goalFromDailyAverage(double.nan), 4000);
    });

    test('increases a low baseline gradually and rounds to 250 steps', () {
      expect(StepGoalPlanner.goalFromDailyAverage(3000), 3500);
      expect(StepGoalPlanner.goalFromDailyAverage(4999), 5500);
    });

    test('does not cap an already high baseline below the user average', () {
      expect(StepGoalPlanner.goalFromDailyAverage(12000), 12000);
      expect(
          StepGoalPlanner.fourWeekTargets(12000), [12000, 12000, 12000, 12000]);
    });

    test('builds a four-week ramp without exceeding 10,000 for low baselines',
        () {
      expect(
        StepGoalPlanner.fourWeekTargets(4000),
        [4500, 5000, 5500, 6000],
      );
      expect(StepGoalPlanner.fourWeekTargets(9000).last, 10000);
    });

    test('calculates BMI and stride distance only with plausible height', () {
      expect(
        StepGoalPlanner.bodyMassIndex(170, 68),
        closeTo(23.53, 0.01),
      );
      expect(StepGoalPlanner.bodyMassIndex(80, 68), isNull);
      expect(StepGoalPlanner.estimatedDistanceKm(10000, 170),
          closeTo(7.055, 0.001));
      expect(StepGoalPlanner.estimatedDistanceKm(10000, null), isNull);
    });
  });
}

class _UnavailableHealth implements Health {
  bool configureRequested = false;
  bool installRequested = false;

  @override
  Future<void> configure() async {
    configureRequested = true;
  }

  @override
  Future<bool> isHealthConnectAvailable() async => false;

  @override
  Future<void> installHealthConnect() async {
    installRequested = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
