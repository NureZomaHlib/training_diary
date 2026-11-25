/// Види активності щоденника тренувань.
library;

import 'constants.dart';

/// Вид активності тренування.
///
/// Перелічення з членами: кожен вид знає свою назву у вхідних даних,
/// метаболічний еквівалент (MET) і те, чи вимірюється для нього дистанція.
enum ActivityType {
  /// Біг.
  running('біг', 9.8, measuresDistance: true),

  /// Велосипед.
  cycling('велосипед', 7.5, measuresDistance: true),

  /// Плавання.
  swimming('плавання', 8.0, measuresDistance: true),

  /// Ходьба.
  walking('ходьба', 3.5, measuresDistance: true),

  /// Силове тренування.
  strength('силове', 5.0, measuresDistance: false),

  /// Йога.
  yoga('йога', 2.5, measuresDistance: false);

  /// Створює вид активності з назвою [label], метаболічним еквівалентом
  /// [met] і ознакою [measuresDistance].
  const ActivityType(this.label, this.met, {required this.measuresDistance});

  /// Назва виду активності у вхідних даних і звіті.
  final String label;

  /// Метаболічний еквівалент: у скільки разів витрата енергії більша, ніж
  /// у стані спокою.
  final double met;

  /// Чи має для цього виду активності сенс дистанція.
  final bool measuresDistance;

  /// Оцінює витрату енергії за тренування тривалістю [duration], ккал.
  ///
  /// Формула: MET × маса тіла (кг) × тривалість (год).
  double caloriesFor(Duration duration, {double weightKg = bodyWeightKg}) =>
      met * weightKg * duration.inMinutes / minutesPerHour;

  /// Знаходить вид активності за назвою [label] або повертає `null`.
  static ActivityType? fromLabel(String label) =>
      values.where((type) => type.label == label).firstOrNull;
}
