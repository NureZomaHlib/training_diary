import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

void main() {
  late Directory directory;
  late String dataPath;
  late StringBuffer out;
  late StringBuffer err;

  /// Виконує застосунок над тимчасовим файлом даних.
  Future<int> run(List<String> arguments, {MockClientHandler? network}) =>
      DiaryCli(
        out: out,
        err: err,
        createClient: () => MockClient(
          network ?? (_) => throw StateError('неочікуване звертання до мережі'),
        ),
      ).run(['--data', dataPath, ...arguments]);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('diary_cli_test');
    dataPath = p.join(directory.path, 'workouts.json');
    out = StringBuffer();
    err = StringBuffer();
    await openWorkoutStore(dataPath)
        .saveAll(splitByValidity(parseAll(rawWorkouts).workouts).valid);
  });

  tearDown(() => directory.delete(recursive: true));

  test('--help друкує перелік команд', () async {
    expect(await run(['--help']), exitSuccess);
    expect('$out', allOf(contains('report'), contains('weather')));
    expect('$err', isEmpty);
  });

  test('невідома команда й некоректна опція дають код 64', () async {
    expect(await run(['nope']), exitUsage);
    expect(await run(['report', '--top', '0']), exitUsage);
    expect(await run(['list', '--activity', 'tennis']), exitUsage);
    expect(await run(['add']), exitUsage);
    expect('$out', isEmpty);
  });

  test('list відбирає й сортує тренування', () async {
    final code = await run([
      'list',
      '--activity=cycling',
      '--sort=distance',
      '--descending',
    ]);
    expect(code, exitSuccess);
    final lines = '$out'.trim().split('\n');
    expect(lines, hasLength(4));
    expect(lines.first, contains('48.7 км'));
    expect(lines.last, 'Знайдено тренувань: 3');
  });

  test('list з некоректною датою дає код 65 і пише в err', () async {
    expect(await run(['list', '--from', '2026-02-30']), exitDataError);
    expect('$err', contains('from'));
  });

  test('report поважає опцію --top', () async {
    expect(await run(['report', '-t', '2']), exitSuccess);
    expect('$out', allOf(contains('Топ-2'), contains('--- Цілі ---')));
  });

  test('add зберігає тренування лише один раз', () async {
    final arguments = [
      ...['add', '--date=2026-11-14', '--activity=running'],
      ...['--duration=0:30', '--distance=5', '--pulse=150'],
      ...['--wellbeing=4', '--device=GRM-4821-7731'],
    ];
    expect(await run(arguments), exitSuccess);
    expect(await run(arguments), exitDataError);
    final saved = await openWorkoutStore(dataPath).load('2026-11-14-running');
    expect(saved?.distanceKm, closeTo(5, 1e-9));
  });

  test('import пропускає некоректні рядки', () async {
    final csv = File(p.join(directory.path, 'in.csv'));
    await csv.writeAsString(
      '2026-12-01;ходьба;0:30;2.5;95;5;XMI-1034-5520\nзламаний\n'
      '2026-12-02;біг;0:30;5;250;4;GRM-4821-7731\n',
    );
    expect(await run(['import', csv.path]), exitSuccess);
    expect('$out', contains('Імпортовано: 1, пропущено рядків: 2'));
    expect('$err', allOf(contains('рядок 2'), contains('рядок 3')));
  });

  test('import неіснуючого файлу дає код 66', () async {
    expect(
      await run(['import', p.join(directory.path, 'none.csv')]),
      exitNoInput,
    );
  });

  test('відмова мережі в команді weather дає код 69', () async {
    final code = await run([
      'weather',
    ], network: (_) async => http.Response('', 503));
    expect(code, exitUnavailable);
    expect('$err', contains('503'));
  });
}
