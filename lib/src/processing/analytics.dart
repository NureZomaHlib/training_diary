/// Конвеєри обробки, групування та сортування тренувань.
library;

import '../core/constants.dart';
import '../core/date_extensions.dart';
import '../model/activity_type.dart';
import '../model/workout.dart';

/// Порівнювач двох тренувань для сортування.
typedef WorkoutComparator = int Function(Workout a, Workout b);

/// Предикат для фільтрації тренувань.
typedef WorkoutPredicate = bool Function(Workout workout);

// ---------------------------------------------------------------------------
// Фабрики предикатів (замикання)
// ---------------------------------------------------------------------------

/// Створює предикат, що відбирає тренування виду [activity].
///
/// Повернена функція захоплює параметр [activity].
WorkoutPredicate byActivity(ActivityType activity) =>
    (workout) => workout.activity == activity;

/// Створює предикат, що відбирає тренування з дистанцією не менше [km].
///
/// Повернена функція захоплює параметр [km].
WorkoutPredicate minDistance(double km) =>
    (workout) => workout.distanceKm >= km;

/// Предикат: тренування з ненульовою дистанцією (біг, велосипед тощо).
bool hasDistance(Workout workout) => workout.distanceKm > 0;

// ---------------------------------------------------------------------------
// Згортання до агрегованих значень
// ---------------------------------------------------------------------------

/// Агреговані показники набору тренувань.
///
/// Метод розширення замінює функції `totalDistance(items)` тощо з
/// лабораторної роботи 1: тепер пишеться `items.totalDistance`.
extension WorkoutStatistics on Iterable<Workout> {
  /// Сумарна дистанція, км.
  double get totalDistance =>
      map((workout) => workout.distanceKm).fold(0, (sum, km) => sum + km);

  /// Сумарна тривалість.
  Duration get totalDuration =>
      map((workout) => workout.duration)
          .fold(Duration.zero, (sum, duration) => sum + duration);

  /// Середній пульс або `null` для порожньої колекції.
  double? get averageHeartRate {
    if (isEmpty) return null;
    final sum = map((workout) => workout.heartRate)
        .fold(0, (total, pulse) => total + pulse);
    return sum / length;
  }

  /// Найтриваліше тренування або `null` для порожньої колекції.
  ///
  /// Використано `fold` з початковим значенням `null`, а не `reduce`, який
  /// кидає виняток на порожній колекції.
  Workout? get longest => fold<Workout?>(
    null,
    (best, workout) =>
        best == null || workout.duration > best.duration ? workout : best,
  );
}

/// Обчислює мінімальний, максимальний і середній пульс тренувань [items].
///
/// Повертає запис із трьох значень або `null` для порожньої колекції.
({int min, int max, double average})? heartRateStats(Iterable<Workout> items) {
  final average = items.averageHeartRate;
  if (average == null) return null;
  final pulses = items.map((workout) => workout.heartRate);
  return (
    min: pulses.fold(maxHeartRate, (a, b) => a < b ? a : b),
    max: pulses.fold(0, (a, b) => a > b ? a : b),
    average: average,
  );
}

/// Знаходить перше інтенсивне тренування (пульс не нижче
/// [highIntensityHeartRate]) або `null`, якщо таких немає.
Workout? firstHighIntensity(Iterable<Workout> items) =>
    items.where((workout) => workout.isHighIntensity).firstOrNull;

// ---------------------------------------------------------------------------
// Перетворення
// ---------------------------------------------------------------------------

/// Обчислює вік запису [workout] у днях відносно дати [today].
int ageInDays(Workout workout, DateTime today) => workout.date.daysUntil(today);

/// Визначає характер навантаження тренування [workout].
///
/// Зіставлення зі зразком об'єкта з охоронцями `when`: перша гілка, чий
/// зразок і охоронець виконуються, визначає результат.
String effortLabel(Workout workout) => switch (workout) {
  Workout(isHighIntensity: true, :final wellbeing)
      when wellbeing <= lowWellbeing =>
    'перевантаження',
  Workout(isHighIntensity: true) => 'інтенсивне',
  Workout(:final activity) when !activity.measuresDistance => 'силове',
  Workout(isLongDistance: true) => 'довге',
  _ => 'помірне',
};

/// Перетворює тренування з дистанцією на пари «опис — темп».
///
/// Конвеєр: фільтрація ([hasDistance]) → перетворення.
List<({String label, int paceSeconds})> paces(Iterable<Workout> items) => items
    .where(hasDistance)
    .map(
      (workout) =>
          (label: workout.title, paceSeconds: workout.paceSecondsPerKm ?? 0),
    )
    .toList();

// ---------------------------------------------------------------------------
// Групування
// ---------------------------------------------------------------------------

/// Групує тренування [items] за видом активності.
Map<ActivityType, List<Workout>> groupByActivity(Iterable<Workout> items) =>
    items.fold(<ActivityType, List<Workout>>{}, (groups, workout) {
      groups.putIfAbsent(workout.activity, () => []).add(workout);
      return groups;
    });

/// Обчислює для кожної групи з [groups] кількість тренувань, сумарну
/// тривалість, сумарну дистанцію та середній пульс.
Map<
  ActivityType,
  ({int count, Duration duration, double distanceKm, double avgHeartRate})
>
summarizeGroups(Map<ActivityType, List<Workout>> groups) => groups.map(
  (activity, items) => MapEntry(activity, (
    count: items.length,
    duration: items.totalDuration,
    distanceKm: items.totalDistance,
    avgHeartRate: items.averageHeartRate ?? 0,
  )),
);

// ---------------------------------------------------------------------------
// Сортування
// ---------------------------------------------------------------------------

/// Порівнює тренування за датою.
int compareByDate(Workout a, Workout b) => a.date.compareTo(b.date);

/// Порівнює тренування за дистанцією.
int compareByDistance(Workout a, Workout b) =>
    a.distanceKm.compareTo(b.distanceKm);

/// Порівнює тренування за тривалістю.
int compareByDuration(Workout a, Workout b) => a.duration.compareTo(b.duration);

/// Повертає нову відсортовану копію [items].
///
/// Записи впорядковуються за критерієм [by]; записи, рівні за ним,
/// додатково впорядковуються за [thenBy], якщо його передано. Напрям
/// сортування задається параметром [ascending] і застосовується до обох
/// критеріїв. Вихідний список не змінюється.
List<Workout> sortWorkouts(
  Iterable<Workout> items, {
  required WorkoutComparator by,
  WorkoutComparator? thenBy,
  bool ascending = true,
}) {
  int compare(Workout a, Workout b) {
    final primary = by(a, b);
    if (primary != 0 || thenBy == null) return primary;
    return thenBy(a, b);
  }

  return [...items]..sort((a, b) => ascending ? compare(a, b) : compare(b, a));
}
