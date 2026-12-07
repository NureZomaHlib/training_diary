import 'package:training_diary/training_diary.dart';

/// Кількість найдовших тренувань у розділі «Топ» звіту.
const int _reportTopCount = 3;

/// Ідентифікатор тренування для демонстрації пошуку в сховищі.
const String _sampleWorkoutId = '2026-10-03-running';

/// Затримка асинхронного сховища в основній програмі.
const Duration _storageLatency = Duration(milliseconds: 50);

/// Точка входу: розбирає вбудовані дані, виводить помилки розбору та
/// валідації, зберігає тренування в асинхронне сховище, а потім друкує
/// текстовий звіт за даними, завантаженими зі сховища.
Future<void> main() async {
  final today = DateTime.now();

  final (:workouts, :errors) = parseAll(rawWorkouts);
  print(
    'Прочитано рядків: ${rawWorkouts.length}, '
    'розібрано: ${workouts.length}, з помилками: ${errors.length}',
  );
  if (errors.isNotEmpty) {
    print('\n--- Помилки розбору ---');
    errors.forEach(print);
  }

  final (:valid, :invalid) = splitByValidity(workouts, today: today);
  if (invalid.isNotEmpty) {
    print('\n--- Порушення допустимих меж ---');
    for (final (:workout, :issues) in invalid) {
      print('${formatWorkout(workout)}\n  → ${issues.join('; ')}');
    }
  }

  // Тренування зберігаються одночасно, а не по черзі.
  final workoutRepository = AsyncRepository<Workout>(latency: _storageLatency);
  await Future.wait(valid.map(workoutRepository.save));
  final stored = await workoutRepository.loadAll();
  final goalRepository = Repository<Goal>()..addAll(trainingGoals);

  print('');
  print(buildReport(stored, topCount: _reportTopCount, today: today));
  print(buildGoalsReport(goalRepository.all, stored));

  final found = await workoutRepository.load(_sampleWorkoutId);
  print(
    'Пошук у сховищі за id «$_sampleWorkoutId»: '
    '${found == null ? 'не знайдено' : '${found.title}, ${found.formattedDistance}'}',
  );
}
