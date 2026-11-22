/// Розбір окремих полів вхідного рядка.
library;

/// Шаблон дати `yyyy-MM-dd` з іменованими групами року, місяця та дня.
final RegExp _datePattern = RegExp(
  r'^(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})$',
);

/// Шаблон тривалості `г:хх` з іменованими групами годин і хвилин.
final RegExp _durationPattern = RegExp(
  r'^(?<hours>\d{1,2}):(?<minutes>[0-5]\d)$',
);

/// Джерело шаблону ідентифікатора трекера: `ABC-1234-5678`.
///
/// Групи: `vendor` — код виробника, `serial` — серійна частина, яка
/// приховується у звіті, `tail` — останні чотири цифри.
const String _deviceIdSource =
    r'(?<vendor>[A-Z]{3})-(?<serial>\d{4})-(?<tail>\d{4})';

/// Шаблон для пошуку ідентифікаторів трекера всередині довільного тексту.
final RegExp deviceIdPattern = RegExp(_deviceIdSource);

/// Шаблон для перевірки, що поле цілком є ідентифікатором трекера.
final RegExp _deviceIdFieldPattern = RegExp('^$_deviceIdSource\$');

/// Розбирає рядок [raw] у дату формату `yyyy-MM-dd`.
///
/// Повертає `null`, якщо рядок не відповідає формату або описує неіснуючу
/// дату. `DateTime.tryParse` сам по собі не відкидає дати на кшталт
/// `2026-02-30` — він нормалізує їх до `2026-03-02`, — тому після розбору
/// місяць і день порівнюються з тими, що були записані у рядку.
DateTime? parseDate(String raw) {
  final match = _datePattern.firstMatch(raw);
  if (match == null) return null;

  final date = DateTime.tryParse(raw);
  if (date == null) return null;

  final month = int.tryParse(match.namedGroup('month') ?? '');
  final day = int.tryParse(match.namedGroup('day') ?? '');
  final isNormalized = date.month != month || date.day != day;
  return isNormalized ? null : date;
}

/// Розбирає рядок [raw] формату `г:хх` у тривалість.
///
/// Повертає `null`, якщо рядок не відповідає формату.
Duration? parseDuration(String raw) {
  final match = _durationPattern.firstMatch(raw);
  if (match == null) return null;

  final hours = int.tryParse(match.namedGroup('hours') ?? '');
  final minutes = int.tryParse(match.namedGroup('minutes') ?? '');
  if (hours == null || minutes == null) return null;

  return Duration(hours: hours, minutes: minutes);
}

/// Перевіряє, що [raw] цілком є ідентифікатором трекера формату
/// `ABC-1234-5678`.
bool isValidDeviceId(String raw) => _deviceIdFieldPattern.hasMatch(raw);
