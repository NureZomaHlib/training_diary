import 'dart:async';
import 'dart:isolate';

import 'package:training_diary/training_diary.dart';

/// Затримка операцій сховища в більшості демонстрацій.
const Duration _latency = Duration(milliseconds: 300);

/// Тривалість однієї операції в порівнянні послідовного й одночасного
/// виконання (пункт 4).
const Duration _slowOperation = Duration(milliseconds: 500);

/// Інтервал між подіями генератора.
const Duration _interval = Duration(milliseconds: 100);

/// Скільки тренувань показувати в демонстраціях потоків.
const int _shownWorkouts = 3;

/// Кількість змодельованих показань пульсу для важкого обчислення.
const int _simulatedSamples = 80000000;

/// Інтервал «таймера-пульсу», який показує, чи вільний головний ізолят.
const Duration _tick = Duration(milliseconds: 50);

/// Глобальна змінна, яку намагається змінити ізолят (пункт 15).
int isolateTouchedCounter = 0;

/// Демонстрація асинхронних засобів Dart на даних щоденника тренувань.
///
/// Без аргументів виконує всі демонстрації. Аргументами можна передати
/// номери пунктів завдання, наприклад `dart run example/async_demo.dart 4 14`.
Future<void> main(List<String> arguments) async {
  final (:workouts, errors: _) = parseAll(rawWorkouts);
  final (:valid, invalid: _) = splitByValidity(workouts);
  final sample = valid.take(_shownWorkouts).toList();

  // Кожна демонстрація прив'язана до номерів пунктів, які вона показує.
  final demos = <(Set<int>, Future<void> Function())>[
    ({3}, () => _forgottenAwait(sample.first)),
    ({4}, () => _sequentialVsParallel(sample)),
    ({5}, () => _groupErrors(sample)),
    ({6}, () => _uncaughtAsyncError(sample.first)),
    ({7, 8}, () => _asyncGenerator(sample)),
    ({9, 10}, () => _controllerBuffering(sample)),
    ({11}, () => _errorInTheMiddle(sample)),
    ({12}, () => _singleVsBroadcast(sample)),
    ({13}, () => _pipeline(valid)),
    ({14}, _isolate),
    ({15}, _isolateGlobal),
  ];

  final selected = arguments.map(int.tryParse).nonNulls.toSet();
  for (final (items, run) in demos) {
    if (selected.isEmpty || items.any(selected.contains)) await run();
  }
}

/// Друкує заголовок демонстрації пункту [item] завдання.
void _header(int item, String title) => print('\n=== П.$item. $title ===');

/// Пункт 3: виклик асинхронної операції без `await`.
Future<void> _forgottenAwait(Workout workout) async {
  _header(3, 'Забутий await');
  final repository = AsyncRepository<Workout>(latency: _latency);

  unawaited(repository.save(workout));
  print('Без await: записів у сховищі одразу після save(): ${repository.size}');

  await repository.save(workout);
  print('З await: записів у сховищі після save(): ${repository.size}');
}

/// Пункт 4: послідовне й одночасне виконання трьох операцій по 500 мс.
Future<void> _sequentialVsParallel(List<Workout> sample) async {
  _header(4, 'Послідовно чи одночасно');
  final repository = AsyncRepository<Workout>(latency: _slowOperation);
  final ids = sample.map((workout) => workout.id).toList();

  final stopwatch = Stopwatch()..start();
  for (final id in ids) {
    await repository.load(id);
  }
  print('Послідовні await: ${stopwatch.elapsedMilliseconds} мс');

  stopwatch.reset();
  await Future.wait(ids.map(repository.load));
  print('Future.wait:      ${stopwatch.elapsedMilliseconds} мс');
}

/// Пункт 5: помилка в одній із трьох одночасних операцій.
Future<void> _groupErrors(List<Workout> sample) async {
  _header(5, 'Помилка в групі операцій');
  final ids = sample.map((workout) => workout.id).toList();
  final repository = AsyncRepository<Workout>(
    latency: _latency,
    failingIds: {ids[1]},
  );
  for (final workout in sample) {
    await repository.save(workout).catchError((Object _) {});
  }

  try {
    final results = await Future.wait(ids.map(repository.load));
    print('Future.wait: $results');
  } on StorageException catch (e) {
    print('Future.wait: перехоплено лише першу помилку — $e');
    print('Future.wait: результати успішних операцій недоступні');
  }

  try {
    await ids.map(repository.load).toList().wait;
  } on ParallelWaitError<List<Workout?>, List<AsyncError?>> catch (e) {
    print('.wait: результати — ${e.values.map((w) => w?.title ?? '—')}');
    print('.wait: помилки   — ${e.errors.map((a) => a?.error ?? '—')}');
  }
}

/// Пункт 6: try/catch навколо виклику без await не ловить помилку.
Future<void> _uncaughtAsyncError(Workout workout) async {
  _header(6, 'Неспіймана асинхронна помилка');
  final repository = AsyncRepository<Workout>(
    latency: _latency,
    failingIds: {workout.id},
  );
  final caughtByZone = Completer<void>();

  runZonedGuarded(
    () {
      try {
        unawaited(repository.load(workout.id));
        print('try: виклик без await завершився без винятку');
      } on StorageException catch (e) {
        print('catch: перехоплено $e');
      }
    },
    (error, _) {
      print('Помилку отримав обробник зони, а не catch: $error');
      caughtByZone.complete();
    },
  );
  await caughtByZone.future;
}

/// Пункти 7 і 8: генератор async* та його лінивість.
Future<void> _asyncGenerator(List<Workout> sample) async {
  _header(7, 'Генератор async* і await for');
  final repository = AsyncRepository<Workout>(latency: Duration.zero);
  for (final workout in sample) {
    await repository.save(workout);
  }
  await for (final workout in repository.watchAll(interval: _interval)) {
    print('await for: ${workout.title}');
  }

  _header(8, 'Лінивість генератора');
  final stream = repository.watchAll(interval: _interval, log: print);
  print('Потік створено, підписки ще немає');
  await Future<void>.delayed(_latency);
  print('Минуло ${_latency.inMilliseconds} мс — тіло генератора не почалося');
  final first = await stream.first;
  print('Після підписки отримано: ${first.title}');
}

/// Пункти 9 і 10: StreamController буферизує події; listen і скасування.
Future<void> _controllerBuffering(List<Workout> sample) async {
  _header(9, 'StreamController: події до підписки');
  final source = DiaryEventSource();
  for (final workout in sample) {
    source.add(WorkoutLogged(workout));
  }
  print('Додано ${sample.length} події, слухач є: ${source.hasListener}');

  _header(10, 'listen() і явне скасування підписки');
  final received = <String>[];
  final subscription = source.events.listen(
    (event) => received.add(describeEvent(event)),
  );
  await Future<void>.delayed(Duration.zero);
  print('Слухач отримав: ${received.join('; ')}');
  await subscription.cancel();
  print('Підписку скасовано');
  await source.close();
}

/// Пункт 11: помилка всередині потоку — await for проти listen.
Future<void> _errorInTheMiddle(List<Workout> sample) async {
  _header(11, 'Помилка в середині потоку');

  DiaryEventSource failingSource() {
    final source = DiaryEventSource()
      ..add(WorkoutLogged(sample[0]))
      ..addError(const StorageException('пошкоджений запис'))
      ..add(WorkoutLogged(sample[1]));
    unawaited(source.close());
    return source;
  }

  final viaAwaitFor = <String>[];
  try {
    await for (final event in failingSource().events) {
      viaAwaitFor.add(describeEvent(event));
    }
  } on StorageException catch (e) {
    viaAwaitFor.add('помилка: ${e.message}');
  }
  print('await for:  ${viaAwaitFor.join(' → ')} (далі потік не читається)');

  final viaListen = <String>[];
  final done = Completer<void>();
  final subscription = failingSource().events.listen(
    (event) => viaListen.add(describeEvent(event)),
    onError: (Object error) => viaListen.add('помилка: $error'),
    onDone: done.complete,
    cancelOnError: false,
  );
  await done.future;
  await subscription.cancel();
  print('listen:     ${viaListen.join(' → ')}');
}

/// Пункт 12: потік одноразової підписки проти широкомовного.
Future<void> _singleVsBroadcast(List<Workout> sample) async {
  _header(12, 'Одноразова підписка проти широкомовного потоку');
  final single = DiaryEventSource();
  final first = single.events.listen((_) {});
  try {
    single.events.listen((_) {});
  } on StateError catch (e) {
    print('Друга підписка на одноразовий потік: $e');
  }
  await first.cancel();
  await single.close();

  final broadcast = DiaryEventSource(broadcast: true);
  final a = <String>[];
  final b = <String>[];
  final subA = broadcast.events.listen((event) => a.add(describeEvent(event)));
  final subB = broadcast.events.listen((event) => b.add(describeEvent(event)));
  broadcast.add(WorkoutLogged(sample.first));
  await Future<void>.delayed(Duration.zero);
  print('Широкомовний: слухач A — ${a.single}, слухач B — ${b.single}');
  await subA.cancel();
  await subB.cancel();
  await broadcast.close();
}

/// Пункт 13: конвеєр where → map → take над подіями.
Future<void> _pipeline(List<Workout> workouts) async {
  _header(13, 'Конвеєр трансформації потоку');
  final source = DiaryEventSource();
  for (final workout in workouts) {
    source.add(WorkoutLogged(workout));
  }
  unawaited(source.close());
  final labels = await longWorkoutLabels(source.events, limit: 2).toList();
  print('Перші два довгі тренування: ${labels.join('; ')}');
}

/// Пункт 14: важке обчислення в головному ізоляті й в окремому.
Future<void> _isolate() async {
  _header(14, 'Важке обчислення: головний ізолят чи Isolate.run');

  var ticks = 0;
  final timer = Timer.periodic(_tick, (_) => ticks++);

  final stopwatch = Stopwatch()..start();
  final local = simulateHeartRateZones(samples: _simulatedSamples);
  final localTime = stopwatch.elapsedMilliseconds;
  final localTicks = ticks;
  await Future<void>.delayed(Duration.zero);
  ticks = 0;

  stopwatch.reset();
  final remote = await simulateHeartRateZonesInIsolate(
    samples: _simulatedSamples,
  );
  final remoteTime = stopwatch.elapsedMilliseconds;
  final remoteTicks = ticks;
  timer.cancel();

  print('Показань пульсу: $_simulatedSamples');
  print('У головному ізоляті: $localTime мс, спрацювань таймера: $localTicks');
  print(
    'В Isolate.run:       $remoteTime мс, спрацювань таймера: $remoteTicks',
  );
  print('Результати однакові: ${sameZoneStats(local, remote)}');
}

/// Пункт 15: зміна глобальної змінної всередині Isolate.run.
Future<void> _isolateGlobal() async {
  _header(15, 'Глобальна змінна та ізолят');
  final insideIsolate = await Isolate.run(() {
    isolateTouchedCounter = 42;
    return isolateTouchedCounter;
  });
  print('Усередині ізоляту змінна дорівнює $insideIsolate');
  print('У головному ізоляті змінна дорівнює $isolateTouchedCounter');
}
