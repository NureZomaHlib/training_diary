/// Форматування текстового звіту за тренуваннями.
library;

import '../core/constants.dart';
import '../core/date_extensions.dart';
import '../model/goal.dart';
import '../model/workout.dart';
import 'analytics.dart';
import 'parsing.dart';

/// Форматує тривалість [duration] як `г:хх`.
String formatDuration(Duration duration) {
  final minutes = (duration.inMinutes % minutesPerHour).toString().padLeft(
    twoDigits,
    '0',
  );
  return '${duration.inHours}:$minutes';
}

/// Форматує темп [secondsPerKm] як `хв:сс /км`.
String formatPace(int secondsPerKm) {
  final minutes = secondsPerKm ~/ secondsPerMinute;
  final seconds = (secondsPerKm % secondsPerMinute).toString().padLeft(
    twoDigits,
    '0',
  );
  return '$minutes:$seconds /км';
}

/// Форматує одне тренування [workout] в рядок таблиці.
///
/// Поля розділяються рядком [separator]; ідентифікатор трекера маскується.
String formatWorkout(Workout workout, {String separator = ' | '}) => [
  workout.date.isoDate,
  workout.activity.label.padRight(activityColumnWidth),
  formatDuration(workout.duration),
  '${workout.distanceKm.toStringAsFixed(fractionDigits)} км',
  '${workout.heartRate} уд/хв',
  'самоп. ${workout.wellbeing}',
  maskDeviceIds(workout.deviceId),
].join(separator);

/// Формує текстовий звіт за списком тренувань [items].
///
/// [topCount] — скільки найдовших за дистанцією тренувань показати;
/// [ascending] — напрям сортування в розділі «Хронологія»;
/// [separator] — роздільник полів у рядках таблиць;
/// [today] — дата, відносно якої рахується вік записів (за замовчуванням —
/// поточна).
String buildReport(
  List<Workout> items, {
  int topCount = 5,
  bool ascending = false,
  String separator = ' | ',
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final buffer = StringBuffer()
    ..writeln('=== ЩОДЕННИК ТРЕНУВАНЬ: ЗВІТ ===')
    ..writeln('Коректних записів: ${items.length}')
    ..writeln();

  if (items.isEmpty) {
    buffer.writeln('Немає даних для звіту.');
    return buffer.toString();
  }

  // Хронологія: сортування за датою, при рівних датах — за тривалістю.
  buffer.writeln(
    '--- Хронологія (${ascending ? 'від старих' : 'від нових'}) ---',
  );
  final chronological = sortWorkouts(
    items,
    by: compareByDate,
    thenBy: compareByDuration,
    ascending: ascending,
  );
  for (final workout in chronological) {
    buffer.writeln(
      '${formatWorkout(workout, separator: separator)}'
      '$separator${ageInDays(workout, now)} дн. тому'
      '$separator${effortLabel(workout)}',
    );
  }
  buffer.writeln();

  // Топ за дистанцією, при рівній дистанції — новіші вище.
  buffer.writeln('--- Топ-$topCount за дистанцією ---');
  final top = sortWorkouts(
    items,
    by: compareByDistance,
    thenBy: compareByDate,
    ascending: false,
  ).take(topCount);
  for (final (index, workout) in top.indexed) {
    buffer.writeln(
      '${index + 1}. ${formatWorkout(workout, separator: separator)}',
    );
  }
  buffer.writeln();

  // Темп для тренувань із дистанцією.
  buffer.writeln('--- Темп (лише тренування з дистанцією) ---');
  for (final (:label, :paceSeconds) in paces(items)) {
    buffer.writeln(
      '${label.padRight(paceLabelColumnWidth)}$separator${formatPace(paceSeconds)}',
    );
  }
  buffer.writeln();

  // Групування за видом активності.
  buffer.writeln('--- За видами активності ---');
  final summary = summarizeGroups(groupByActivity(items));
  for (final MapEntry(key: activity, value: stats) in summary.entries) {
    buffer.writeln(
      [
        activity.label.padRight(activityColumnWidth),
        '${stats.count} трен.',
        formatDuration(stats.duration),
        '${stats.distanceKm.toStringAsFixed(fractionDigits)} км',
        'сер. пульс ${stats.avgHeartRate.toStringAsFixed(fractionDigits)}',
      ].join(separator),
    );
  }
  buffer.writeln();

  // Загальні агреговані значення.
  final longest = items.longest;
  final firstIntense = firstHighIntensity(items);
  final goodDays = items.where((w) => w.wellbeing >= goodWellbeing).length;
  final lastWorkout = sortWorkouts(items, by: compareByDate).last;

  buffer.writeln('--- Підсумки ---');
  // Запис із трьох значень розкладається зразком, який водночас перевіряє
  // результат на null.
  if (heartRateStats(items) case (:final min, :final max, :final average)) {
    buffer.writeln(
      'Пульс: мін. $min, макс. $max, '
      'сер. ${average.toStringAsFixed(fractionDigits)} уд/хв',
    );
  }
  buffer
    ..writeln(
      'Сумарна дистанція: '
      '${items.totalDistance.toStringAsFixed(fractionDigits)} км',
    )
    ..writeln('Сумарний час: ${formatDuration(items.totalDuration)}')
    ..writeln(
      'Середній пульс: '
      '${(items.averageHeartRate ?? 0).toStringAsFixed(fractionDigits)} уд/хв',
    )
    ..writeln(
      'Найдовше тренування: '
      '${longest == null ? '—' : formatWorkout(longest, separator: separator)}',
    )
    ..writeln(
      'Перше інтенсивне (пульс ≥ $highIntensityHeartRate): '
      '${firstIntense == null ? 'немає' : firstIntense.date.isoDate}',
    )
    ..writeln('Тренувань із самопочуттям ≥ $goodWellbeing: $goodDays')
    ..writeln('Днів від останнього тренування: ${ageInDays(lastWorkout, now)}');

  return buffer.toString();
}

/// Форматує частку [value] (від 0 до 1) як смугу прогресу з відсотками.
String formatProgress(double value) {
  final filled = (value * progressBarWidth).round();
  final bar = '#' * filled + '-' * (progressBarWidth - filled);
  return '[$bar] ${(value * percent).round()}%';
}

/// Формує розділ звіту з прогресом цілей [goals] за тренуваннями
/// [workouts].
String buildGoalsReport(Iterable<Goal> goals, Iterable<Workout> workouts) {
  final buffer = StringBuffer()..writeln('--- Цілі ---');
  for (final goal in goals) {
    final progress = goal.progress(workouts);
    buffer.writeln(
      '${formatProgress(progress)} ${goal.title} '
      '[${goalKind(goal)}]${goal.isAchievedBy(workouts) ? ' ✓' : ''}',
    );
  }
  return buffer.toString();
}
