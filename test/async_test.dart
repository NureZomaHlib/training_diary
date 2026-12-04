import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

void main() {
  Workout workout(int day, {double km = 8}) => Workout(
    date: DateTime(2026, 10, day),
    activity: ActivityType.running,
    duration: const Duration(minutes: 45),
    distanceKm: km,
    heartRate: 140,
    wellbeing: 4,
    deviceId: 'GRM-4821-7731',
  );

  final first = workout(1);
  final second = workout(2, km: 25);

  group('AsyncRepository', () {
    late AsyncRepository<Workout> repository;

    setUp(() async {
      repository = AsyncRepository<Workout>(latency: Duration.zero);
      await repository.save(first);
      await repository.save(second);
    });

    test('save і load повертають збережене тренування', () async {
      expect(await repository.load(first.id), first);
    });

    test('load повертає null для відсутнього id', () async {
      expect(await repository.load('немає'), isNull);
    });

    test('delete видаляє тренування й повідомляє, чи воно було', () async {
      expect(await repository.delete(first.id), isTrue);
      expect(await repository.delete(first.id), isFalse);
      expect(await repository.loadAll(), [second]);
    });
  });
}
