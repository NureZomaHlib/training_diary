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

    test('watchAll видає тренування в порядку збереження', () async {
      await expectLater(
        repository.watchAll(interval: Duration.zero),
        emitsInOrder([first, second, emitsDone]),
      );
    });

    test('watchAll не виконує тіло генератора до підписки', () async {
      final log = <String>[];
      final stream = repository.watchAll(interval: Duration.zero, log: log.add);
      await Future<void>.delayed(Duration.zero);
      expect(log, isEmpty);
      await stream.first;
      expect(log, hasLength(1));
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

  group('DiaryEventSource', () {
    late DiaryEventSource source;

    setUp(() => source = DiaryEventSource());

    test('передає події, додані до підписки, у тому самому порядку', () async {
      source
        ..add(WorkoutLogged(first))
        ..add(WorkoutRemoved(first.id))
        ..add(WorkoutLogged(second));
      unawaited(source.close());
      await expectLater(
        source.events.map(describeEvent),
        emitsInOrder([
          'додано: ${first.title}',
          'видалено: ${first.id}',
          'додано: ${second.title}',
          emitsDone,
        ]),
      );
    });

    test('помилка в середині потоку не обриває його', () async {
      source
        ..add(WorkoutLogged(first))
        ..addError(const StorageException('пошкоджений запис'))
        ..add(WorkoutLogged(second));
      unawaited(source.close());
      await expectLater(
        source.events,
        emitsInOrder([
          isA<WorkoutLogged>(),
          emitsError(isA<StorageException>()),
          isA<WorkoutLogged>(),
          emitsDone,
        ]),
      );
    });

    test('на одноразовий потік не можна підписатися двічі', () async {
      final subscription = source.events.listen((_) {});
      expect(() => source.events.listen((_) {}), throwsStateError);
      await subscription.cancel();
    });

    test('широкомовний потік доставляє подію всім слухачам', () async {
      final broadcast = DiaryEventSource(broadcast: true);
      final a = <DiaryEvent>[];
      final b = <DiaryEvent>[];
      final subA = broadcast.events.listen(a.add);
      final subB = broadcast.events.listen(b.add);
      broadcast.add(const GoalAchieved(FrequencyGoal('g', 1)));
      await Future<void>.delayed(Duration.zero);
      expect(a.single, isA<GoalAchieved>());
      expect(b.single, isA<GoalAchieved>());
      await subA.cancel();
      await subB.cancel();
      await broadcast.close();
    });

    test('широкомовний потік губить події, додані без слухачів', () async {
      final broadcast = DiaryEventSource(broadcast: true)
        ..add(WorkoutLogged(first));
      final received = <DiaryEvent>[];
      final subscription = broadcast.events.listen(received.add);
      await Future<void>.delayed(Duration.zero);
      expect(received, isEmpty);
      await subscription.cancel();
      await broadcast.close();
    });

    test('конвеєр where → map → take відбирає довгі тренування', () async {
      for (final item in [first, second, workout(4, km: 30), third]) {
        source.add(WorkoutLogged(item));
      }
      unawaited(source.close());
      await expectLater(
        longWorkoutLabels(source.events, limit: 1),
        emitsInOrder([second.distanceLabel, emitsDone]),
      );
    });

    // Майбутнє close() одноразового потоку без слухача не завершиться, доки
    // хтось не отримає подію завершення, тому його не чекаємо.
    tearDown(() => unawaited(source.close()));
  });

  group('ізолят', () {
    test('Isolate.run дає той самий результат, що й головний ізолят', () async {
      const samples = 100000;
      final local = simulateHeartRateZones(samples: samples);
      final remote = await simulateHeartRateZonesInIsolate(samples: samples);
      expect(sameZoneStats(local, remote), isTrue);
      expect(remote.samplesInZone.fold(0, (sum, n) => sum + n), samples);
    });
  });
}
