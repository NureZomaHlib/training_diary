import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

void main() {
  final run = Workout.fromCsv('2026-10-03;біг;1:48;21.1;168;2;GRM-4821-7731');
  final yoga = Workout.fromCsv('2026-09-18;йога;0:45;0;94;5;XMI-1034-5520');

  late AsyncRepository<Workout> store;
  late List<String> log;
  late Handler handler;

  setUp(() async {
    store = AsyncRepository<Workout>(latency: Duration.zero);
    await store.save(run);
    await store.save(yoga);
    log = [];
    handler = buildDiaryHandler(store, log: log.add);
  });

  /// Надсилає запит обробнику без справжньої мережі.
  Future<(int, Object?)> send(
    String method,
    String path, {
    Object? body,
  }) async {
    final response = await handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        body: body == null || body is String ? body : jsonEncode(body),
      ),
    );
    expect(response.headers['content-type'], jsonContentType);
    final Object? decoded = jsonDecode(await response.readAsString());
    return (response.statusCode, decoded);
  }

  test('GET /workouts повертає всі тренування', () async {
    final (status, body) = await send('GET', '/workouts');
    expect(status, 200);
    expect(body, [run.toJson(), yoga.toJson()]);
  });

  test('GET /workouts фільтрує за параметрами запиту', () async {
    final (_, byActivity) = await send('GET', '/workouts?activity=yoga');
    expect(byActivity, [yoga.toJson()]);
    final (_, combined) = await send(
      'GET',
      '/workouts?minDistance=20&from=2026-10-03&to=2026-10-03',
    );
    expect(combined, [run.toJson()]);
  });

  test('GET /workouts з некоректним фільтром дає 400', () async {
    final (status, _) = await send('GET', '/workouts?minDistance=abc');
    expect(status, 400);
  });

  test('GET /workouts/<id> повертає тренування або 404', () async {
    final (found, body) = await send('GET', '/workouts/${run.id}');
    expect(found, 200);
    expect(body, run.toJson());
    final (missing, _) = await send('GET', '/workouts/none');
    expect(missing, 404);
  });

  test('POST /workouts створює тренування', () async {
    final json = run.toJson()..['date'] = '2026-10-04';
    final (status, body) = await send('POST', '/workouts', body: json);
    expect(status, 201);
    expect(body, containsPair('id', '2026-10-04-running'));
    expect(store.size, 3);
  });

  test('POST /workouts з некоректним тілом дає 400', () async {
    for (final body in <Object>[
      'не JSON',
      <Object>[],
      {'date': '2026-10-04'},
      run.toJson()..['heartRate'] = 999,
    ]) {
      final (status, _) = await send('POST', '/workouts', body: body);
      expect(status, 400, reason: '$body');
    }
    expect(store.size, 2);
  });

  test('POST /workouts з наявним тренуванням дає 409', () async {
    final (status, _) = await send('POST', '/workouts', body: run.toJson());
    expect(status, 409);
  });

  test('невідомий маршрут дає 404 у форматі JSON', () async {
    final (status, body) = await send('GET', '/nope');
    expect(status, 404);
    expect(body, containsPair('error', anything));
  });

  test('збій сховища дає 500 без подробиць для клієнта', () async {
    handler = buildDiaryHandler(_BrokenStore(), log: log.add);
    final (status, body) = await send('GET', '/workouts');
    expect(status, 500);
    expect('$body', isNot(contains('секретний шлях')));
    expect(log.first, contains('секретний шлях'));
  });

  test('кожен запит потрапляє до журналу', () async {
    await send('GET', '/workouts/none');
    expect(log.single, startsWith('GET /workouts/none → 404'));
  });
}

/// Сховище, яке завжди пошкоджене.
class _BrokenStore extends AsyncRepository<Workout> {
  @override
  Future<List<Workout>> loadAll() async =>
      throw const FormatException('секретний шлях');
}
