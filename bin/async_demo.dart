import 'dart:async';

import 'package:training_diary/training_diary.dart';

/// Затримка операцій сховища в більшості демонстрацій.
const Duration _latency = Duration(milliseconds: 300);

/// Тривалість однієї операції в порівнянні послідовного й одночасного
/// виконання (пункт 4).
const Duration _slowOperation = Duration(milliseconds: 500);

/// Скільки тренувань показувати в демонстраціях потоків.
const int _shownWorkouts = 3;

/// Демонстрація асинхронних засобів Dart на даних щоденника тренувань.
///
/// Без аргументів виконує всі демонстрації. Аргументами можна передати
/// номери пунктів завдання, наприклад `dart run bin/async_demo.dart 4 5`.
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
