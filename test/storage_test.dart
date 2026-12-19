import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

void main() {
  const line = '2026-10-03;біг;1:48;21.1;168;2;GRM-4821-7731';
  final run = Workout.fromCsv(line);
  final yoga = Workout.fromCsv('2026-09-18;йога;0:45;0;94;5;XMI-1034-5520');

  group('серіалізація Workout', () {
    test('toJson → jsonEncode → fromJson відновлює рівний об\'єкт', () {
      final Object? decoded = jsonDecode(jsonEncode(run.toJson()));
      expect(decoded, isA<Map<String, Object?>>());
      expect(Workout.fromJson(decoded as Map<String, Object?>), run);
    });

    test('ціла дистанція в JSON перетворюється на double', () {
      final json = run.toJson()..['distanceKm'] = 21;
      expect(Workout.fromJson(json).distanceKm, closeTo(21, 1e-9));
    });

    test('відсутнє поле й неправильний тип дають FormatException', () {
      expect(
        () => Workout.fromJson(run.toJson()..remove('date')),
        throwsFormatException,
      );
      expect(
        () => Workout.fromJson(run.toJson()..['heartRate'] = '168'),
        throwsFormatException,
      );
    });

    test('неіснуюча дата й невідомий вид дають FormatException', () {
      expect(
        () => Workout.fromJson(run.toJson()..['date'] = '2026-02-30'),
        throwsFormatException,
      );
      expect(
        () => Workout.fromJson(run.toJson()..['activity'] = 'tennis'),
        throwsFormatException,
      );
    });
  });

  group('JsonFileStore', () {
    late Directory directory;
    late String path;
    late JsonFileStore<Workout> store;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('diary_test');
      path = p.join(directory.path, 'nested', 'workouts.json');
      store = openWorkoutStore(path);
    });

    tearDown(() => directory.delete(recursive: true));

    test('відсутній файл означає порожнє сховище', () async {
      expect(await store.loadAll(), isEmpty);
      expect(await store.load(run.id), isNull);
    });

    test('збережені дані читає нове сховище над тим самим файлом', () async {
      await store.saveAll([run, yoga]);
      expect(await openWorkoutStore(path).loadAll(), [run, yoga]);
    });

    test('insert не перезаписує наявне тренування', () async {
      expect(await store.insert(run), isTrue);
      expect(await store.insert(run), isFalse);
      expect(await store.loadAll(), hasLength(1));
    });

    test('delete повідомляє, чи було тренування', () async {
      await store.save(run);
      expect(await store.delete(run.id), isTrue);
      expect(await store.delete(run.id), isFalse);
    });

    test('одночасні збереження не гублять записів', () async {
      final items = [
        for (var day = 1; day <= 20; day++)
          Workout.fromJson(
            run.toJson()
              ..['date'] = '2026-10-${day.toString().padLeft(2, '0')}',
          ),
      ];
      await Future.wait(items.map(store.save));
      expect(await store.loadAll(), hasLength(items.length));
    });

    test('пошкоджений файл дає помилку, але не блокує чергу змін', () async {
      final file = File(path);
      await file.create(recursive: true);
      await file.writeAsString('{"не": "масив"}');
      await expectLater(store.save(run), throwsFormatException);
      await file.writeAsString('[]');
      await store.save(run);
      expect(await store.loadAll(), [run]);
    });

    test('readWorkoutFile читає файл потоком і нумерує рядки', () async {
      final csv = File(p.join(directory.path, 'big.csv'));
      final sink = csv.openWrite();
      for (var i = 0; i < 20000; i++) {
        sink.writeln(line);
      }
      sink
        ..writeln()
        ..writeln('зламаний рядок');
      await sink.close();

      var parsed = 0;
      final failedLines = <int>[];
      await for (final (:line, :result) in readWorkoutFile(csv.path)) {
        result.error == null ? parsed++ : failedLines.add(line);
      }
      expect(parsed, 20000);
      expect(failedLines, [20002]);
    });
  });
}
