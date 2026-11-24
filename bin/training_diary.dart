import 'package:training_diary/training_diary.dart';

/// Кількість найдовших тренувань у розділі «Топ» звіту.
const int _reportTopCount = 3;

/// Ідентифікатор тренування для демонстрації пошуку в сховищі.
const String _sampleWorkoutId = '2026-10-03-running';

/// Точка входу: розбирає вбудовані дані, виводить помилки розбору та
/// валідації, а потім — текстовий звіт.
void main() {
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

  // Одна реалізація сховища для двох різних сутностей.
  final workoutRepository = Repository<Workout>()..addAll(valid);
  final goalRepository = Repository<Goal>()..addAll(trainingGoals);

  print('');
  print(
    buildReport(
      workoutRepository.all.toList(),
      topCount: _reportTopCount,
      today: today,
    ),
  );
  print(buildGoalsReport(goalRepository.all, workoutRepository.all));

  final found = workoutRepository.findById(_sampleWorkoutId);
  print(
    'Пошук у сховищі за id «$_sampleWorkoutId»: '
    '${found == null ? 'не знайдено' : '${found.title}, ${found.formattedDistance}'}',
  );
}
