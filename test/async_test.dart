import 'dart:async';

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
  final third = workout(3);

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

    test('операція з недоступним записом завершується помилкою', () async {
      final failing = AsyncRepository<Workout>(
        latency: Duration.zero,
        failingIds: {third.id},
      );
      await expectLater(
        failing.save(third),
        throwsA(isA<StorageException>().having((e) => e.id, 'id', third.id)),
      );
    });

    test('save без await ще не змінив сховище', () async {
      final pending = repository.save(third);
      expect(repository.size, 2);
      await pending;
      expect(repository.size, 3);
    });

    test('.wait збирає і результати, і помилки', () async {
      final failing = AsyncRepository<Workout>(
        latency: Duration.zero,
        failingIds: {third.id},
      );
      await expectLater(
        [failing.load(first.id), failing.load(third.id)].wait,
        throwsA(isA<ParallelWaitError<List<Workout?>, List<AsyncError?>>>()),
      );
    });
  });
}
