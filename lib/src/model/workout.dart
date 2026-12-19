/// Клас тренування — основна сутність щоденника.
library;

import '../core/constants.dart';
import '../core/date_extensions.dart';
import '../core/field_parsers.dart';
import 'activity_type.dart';
import 'diary_entry.dart';

/// Перевірені поля тренування, розібрані з рядка CSV або об'єкта JSON.
typedef _WorkoutFields = ({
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
class const Workout({
  /// Дата тренування.
  required final DateTime date,

  /// Вид активності.
  required final ActivityType activity,

  /// Тривалість.
  required final Duration duration,

  /// Дистанція, км.
  @override required final double distanceKm,

  /// Середній пульс, уд./хв.
  required final int heartRate,

  /// Самопочуття за шкалою 1–5.
  required final int wellbeing,

  /// Ідентифікатор фітнес-трекера, яким записано тренування.
  required final String deviceId,
}) extends DiaryEntry with DistanceMeasured {
  /// Створює тренування із заданими значеннями полів.
  this;

  /// Розбирає тренування з рядка [line] формату CSV.
  ///
  /// Кидає [FormatException], якщо рядок не відповідає формату: конструктор
  /// не може повернути `null`, тому про помилку він повідомляє винятком.
  Workout.fromCsv(String line) : this._fromFields(_parseFields(line));

  /// Відновлює тренування з об'єкта [json], створеного методом [toJson].
  ///
  /// Кидає [FormatException], якщо поля немає, воно має інший тип або
  /// неприпустимий формат.
  Workout.fromJson(Map<String, Object?> json)
    : this._fromFields(_fieldsFromJson(json));

  /// Створює тренування з уже розібраних полів [fields].
  Workout._fromFields(_WorkoutFields fields)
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

  /// Перетворює тренування на об'єкт для серіалізації у JSON.
  Map<String, Object?> toJson() => {
    'id': id,
    'date': date.isoDate,
    'activity': activity.name,
    'durationMinutes': duration.inMinutes,
    'distanceKm': distanceKm,
    'heartRate': heartRate,
    'wellbeing': wellbeing,
    'deviceId': deviceId,
  };

  /// Перетворює [json] на типізовані поля або кидає [FormatException].
  ///
  /// `jsonDecode` не знає типів полів, тому кожне значення явно приводиться
  /// до очікуваного типу. Невдале приведення кидає [TypeError] — помилку
  /// програми, а не даних, тому вона замінюється на [FormatException].
  static _WorkoutFields _fieldsFromJson(Map<String, Object?> json) {
    try {
      final date = json['date'] as String;
      final activity = json['activity'] as String;
      final deviceId = json['deviceId'] as String;
      return (
        date: parseDate(date) ?? _fail('некоректна дата «$date»'),
        activity:
            ActivityType.fromName(activity) ??
            _fail('невідомий вид активності «$activity»'),
        duration: Duration(minutes: json['durationMinutes'] as int),
        distanceKm: (json['distanceKm'] as num).toDouble(),
        heartRate: json['heartRate'] as int,
        wellbeing: json['wellbeing'] as int,
        deviceId: isValidDeviceId(deviceId)
            ? deviceId
            : _fail('ідентифікатор трекера «$deviceId» має невірний формат'),
      );
    } on TypeError {
      _fail('відсутнє поле тренування або значення не того типу');
    }
  }

  /// Розбирає рядок [line] на типізовані поля або кидає [FormatException].
  static _WorkoutFields _parseFields(String line) {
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
