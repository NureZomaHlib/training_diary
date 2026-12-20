/// Фільтр тренувань за параметрами запиту.
library;

import '../core/field_parsers.dart';
import '../model/activity_type.dart';
import '../model/workout.dart';

/// Умови відбору тренувань; умова `null` не перевіряється.
///
/// Той самий фільтр використовують команда `list` і маршрут
/// `GET /workouts`.
class const WorkoutFilter({
  /// Вид активності.
  final ActivityType? activity,

  /// Найменша дистанція, км.
  final double? minDistanceKm,

  /// Найраніша дата, включно.
  final DateTime? from,

  /// Найпізніша дата, включно.
  final DateTime? to,
}) {
  /// Створює фільтр із заданими умовами.
  this;

  /// Розбирає умови з текстових [parameters] з ключами `activity`,
  /// `minDistance`, `from` і `to`.
  ///
  /// Кидає [FormatException], якщо значення умови некоректне.
  factory WorkoutFilter.parse(Map<String, String> parameters) => WorkoutFilter(
    activity: _parse(parameters, 'activity', ActivityType.fromName),
    minDistanceKm: _parse(parameters, 'minDistance', double.tryParse),
    from: _parse(parameters, 'from', parseDate),
    to: _parse(parameters, 'to', parseDate),
  );

  /// Чи відповідає [workout] усім умовам.
  bool matches(Workout workout) {
    final WorkoutFilter(:activity, :minDistanceKm, :from, :to) = this;
    return (activity == null || workout.activity == activity) &&
        (minDistanceKm == null || workout.distanceKm >= minDistanceKm) &&
        (from == null || !workout.date.isBefore(from)) &&
        (to == null || !workout.date.isAfter(to));
  }

  /// Розбирає параметр [name] функцією [parser]; відсутній параметр дає
  /// `null`.
  static T? _parse<T extends Object>(
    Map<String, String> parameters,
    String name,
    T? Function(String raw) parser,
  ) {
    final raw = parameters[name];
    if (raw == null) return null;
    return parser(raw) ??
        (throw FormatException('некоректне значення $name: «$raw»'));
  }
}
