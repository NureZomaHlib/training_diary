import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

void main() {
  Workout workout({
    int heartRate = 140,
    int wellbeing = 4,
    double km = 8,
    ActivityType activity = ActivityType.running,
  }) => Workout(
    date: DateTime(2026, 10, 3),
    activity: activity,
    duration: const Duration(minutes: 45),
    distanceKm: km,
    heartRate: heartRate,
    wellbeing: wellbeing,
    deviceId: 'GRM-4821-7731',
  );

  group('Repository', () {
    test('зберігає й знаходить елементи за id', () {
      final repository = Repository<Workout>()..add(workout());
      expect(repository.length, 1);
      expect(repository.findById('2026-10-03-running'), workout());
      expect(repository.findById('немає'), isNull);
    });

    test('замінює елемент з тим самим id і видаляє', () {
      final repository = Repository<Workout>()
        ..addAll([workout(km: 5), workout(km: 10)]);
      expect(repository.length, 1);
      expect(repository.all.single.distanceKm, 10);
      expect(repository.remove('2026-10-03-running'), isTrue);
      expect(repository.remove('2026-10-03-running'), isFalse);
    });

    test('працює з іншим типом сутностей', () {
      final goals = Repository<Goal>()..addAll(trainingGoals);
      expect(goals.findById('time-20h'), isA<DurationGoal>());
      expect(goals.where((goal) => goal is DistanceGoal), hasLength(2));
    });
  });

  group('розширення DateTime', () {
    test('isoDate і daysUntil', () {
      final date = DateTime(2026, 3, 7, 23, 59);
      expect(date.isoDate, '2026-03-07');
      expect(date.daysUntil(DateTime(2026, 3, 10, 1)), 3);
    });
  });
}
