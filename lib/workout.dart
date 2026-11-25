/// Клас тренування — основна сутність щоденника.
library;

import 'activity_type.dart';
import 'constants.dart';
import 'date_extensions.dart';
import 'diary_entry.dart';
import 'field_parsers.dart';

/// Поля тренування, розібрані з рядка CSV.
typedef _CsvFields = ({
  DateTime date,
  ActivityType activity,
  Duration duration,
  double distanceKm,
  int heartRate,
  int wellbeing,
  String deviceId,
});

/// Одне тренування зі щоденника.
///
/// Клас незмінний: усі поля `final`, конструктор константний. Два
/// тренування рівні, якщо рівні всі їхні поля.
class Workout extends DiaryEntry with DistanceMeasured {
  /// Створює тренування із заданими значеннями полів.
  const Workout({
    required this.date,
    required this.activity,
    required this.duration,
    required this.distanceKm,
    required this.heartRate,
    required this.wellbeing,
    required this.deviceId,
  });

  /// Розбирає тренування з рядка [line] формату CSV.
  ///
  /// Кидає [FormatException], якщо рядок не відповідає формату: конструктор
  /// не може повернути `null`, тому про помилку він повідомляє винятком.
  Workout.fromCsv(String line) : this._fromFields(_parseFields(line));

  /// Створює тренування з уже розібраних полів [fields].
  Workout._fromFields(_CsvFields fields)
    : this(
        date: fields.date,
        activity: fields.activity,
        duration: fields.duration,
        distanceKm: fields.distanceKm,
        heartRate: fields.heartRate,
        wellbeing: fields.wellbeing,
        deviceId: fields.deviceId,
      );

  /// Повертає тренування для рядка [line], розбираючи кожен рядок лише
  /// один раз.
  ///
  /// Для рядка, який уже розбирали, повертається той самий екземпляр.
  /// Генеративний конструктор так не вміє — він завжди створює новий
  /// об'єкт, — тому кешування реалізовано фабричним конструктором.
  factory Workout.cached(String line) =>
      _cache.putIfAbsent(line, () => Workout.fromCsv(line));

  /// Кеш тренувань, розібраних конструктором [Workout.cached].
  static final Map<String, Workout> _cache = {};

  /// Дата тренування.
  final DateTime date;

  /// Вид активності.
  final ActivityType activity;

  /// Тривалість.
  final Duration duration;

  /// Дистанція, км.
  @override
  final double distanceKm;

  /// Середній пульс, уд./хв.
  final int heartRate;

  /// Самопочуття за шкалою 1–5.
  final int wellbeing;

  /// Ідентифікатор фітнес-трекера, яким записано тренування.
  final String deviceId;

  @override
  String get id => '${date.isoDate}-${activity.name}';

  @override
  String get title => '${activity.label} ${date.isoDate}';

  /// Темп у секундах на кілометр або `null`, якщо дистанція нульова.
  int? get paceSecondsPerKm =>
      distanceKm > 0 ? (duration.inSeconds / distanceKm).round() : null;

  /// Чи є тренування інтенсивним (пульс не нижче [highIntensityHeartRate]).
  bool get isHighIntensity => heartRate >= highIntensityHeartRate;

  /// Оцінка витрати енергії, ккал.
  double get calories => activity.caloriesFor(duration);

  /// Розбирає рядок [line] на типізовані поля або кидає [FormatException].
  static _CsvFields _parseFields(String line) {
    final parts = line
        .split(fieldSeparator)
        .map((part) => part.trim())
        .toList();
    if (parts case [
      final rawDate,
      final rawActivity,
      final rawDuration,
      final rawDistance,
      final rawHeartRate,
      final rawWellbeing,
      final deviceId,
    ]) {
      return (
        date: parseDate(rawDate) ?? _fail('некоректна дата «$rawDate»'),
        activity:
            ActivityType.fromLabel(rawActivity) ??
            _fail('невідомий вид активності «$rawActivity»'),
        duration:
            parseDuration(rawDuration) ??
            _fail('тривалість «$rawDuration» не у форматі г:хх'),
        distanceKm:
            double.tryParse(rawDistance) ??
            _fail('дистанція «$rawDistance» не є числом'),
        heartRate:
            int.tryParse(rawHeartRate) ??
            _fail('пульс «$rawHeartRate» не є цілим числом'),
        wellbeing:
            int.tryParse(rawWellbeing) ??
            _fail('самопочуття «$rawWellbeing» не є цілим числом'),
        deviceId: isValidDeviceId(deviceId)
            ? deviceId
            : _fail('ідентифікатор трекера «$deviceId» має невірний формат'),
      );
    }
    _fail('очікувалося $expectedFieldCount полів, отримано ${parts.length}');
  }

  /// Кидає [FormatException] з повідомленням [message].
  static Never _fail(String message) => throw FormatException(message);

  @override
  bool operator ==(Object other) =>
      other is Workout &&
      other.date == date &&
      other.activity == activity &&
      other.duration == duration &&
      other.distanceKm == distanceKm &&
      other.heartRate == heartRate &&
      other.wellbeing == wellbeing &&
      other.deviceId == deviceId;

  @override
  int get hashCode => Object.hash(
    date,
    activity,
    duration,
    distanceKm,
    heartRate,
    wellbeing,
    deviceId,
  );

  @override
  String toString() =>
      'Workout(${date.isoDate}, '
      '${activity.label}, ${duration.inMinutes} хв, $distanceKm км, '
      '$heartRate уд/хв, самопочуття $wellbeing)';
}
