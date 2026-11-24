import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

void main() {
  Workout workout(ActivityType activity, double km, {int wellbeing = 4}) =>
      Workout(
        date: DateTime(2026, 11, 1),
        activity: activity,
        duration: const Duration(hours: 1),
        distanceKm: km,
        heartRate: 140,
        wellbeing: wellbeing,
        deviceId: 'GRM-4821-7731',
      );

  final workouts = [
    workout(ActivityType.running, 10),
    workout(ActivityType.running, 20),
    workout(ActivityType.cycling, 40, wellbeing: 2),
  ];

  group('progress — поліморфний метод', () {
    test('DistanceGoal враховує лише свій вид активності', () {
      const goal = DistanceGoal('run', 60, activity: ActivityType.running);
      expect(goal.progress(workouts), 0.5);
    });

    test('DistanceGoal без виду активності враховує все', () {
      expect(const DistanceGoal('all', 70).progress(workouts), 1);
      expect(const DistanceGoal('all', 70).isAchievedBy(workouts), isTrue);
    });

    test('DurationGoal рахує сумарний час', () {
      const goal = DurationGoal('time', Duration(hours: 6));
      expect(goal.progress(workouts), 0.5);
    });

    test('FrequencyGoal враховує мінімальне самопочуття', () {
      expect(const FrequencyGoal('freq', 4).progress(workouts), 0.5);
    });

    test('прогрес не перевищує 1', () {
      expect(const DistanceGoal('small', 1).progress(workouts), 1);
    });
  });

  test('goalKind враховує всі підтипи та охоронця when', () {
    expect(goalKind(const DistanceGoal('a', 150)), 'дистанція (довга)');
    expect(goalKind(const DistanceGoal('b', 50)), 'дистанція');
    expect(goalKind(const DurationGoal('c', Duration(hours: 1))), 'час');
    expect(goalKind(const FrequencyGoal('d', 3)), 'регулярність');
  });

  group('домішка DistanceMeasured', () {
    test('працює однаково для тренування й цілі', () {
      final DistanceMeasured run = workout(ActivityType.running, 21.1);
      const DistanceMeasured goal = DistanceGoal('g', 21.1);
      expect(run.formattedDistance, goal.formattedDistance);
      expect(run.isLongDistance, isTrue);
      expect(goal.distanceLabel, 'Подолати 21.1 км — 21.1 км');
    });
  });

  test('formatProgress малює смугу з відсотками', () {
    expect(formatProgress(0.5), '[##########----------] 50%');
  });
}
