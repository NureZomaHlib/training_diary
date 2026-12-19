/// Розбір вхідних рядків у тренування.
library;

import '../core/constants.dart';
import '../core/field_parsers.dart';
import '../model/workout.dart';

/// Результат розбору одного рядка.
///
/// Рівно одне з полів має значення: [value] — розібране тренування,
/// або [error] — опис причини, з якої рядок не вдалося розібрати.
typedef ParseResult = ({Workout? value, String? error});

/// Розбирає рядок [line] у тренування.
///
/// Ніколи не кидає винятків. Розбір виконує конструктор
/// [Workout.fromCsv], який повідомляє про помилку винятком; тут виняток
/// перехоплюється й перетворюється на запис з описом помилки. Це єдине
/// місце програми, де використовується `try/catch`.
ParseResult parseLine(String line) {
  try {
    return (value: Workout.fromCsv(line), error: null);
  } on FormatException catch (e) {
    return (value: null, error: e.message);
  }
}

/// Створює лічильник, який при кожному виклику повертає наступне число,
/// починаючи з 1.
///
/// Повернена функція є замиканням: вона захоплює локальну змінну `count`,
/// яка живе доти, доки існує сама функція-лічильник.
int Function() makeCounter() {
  var count = 0;
  return () => ++count;
}

/// Розбирає всі рядки [lines].
///
/// Повертає розібрані тренування та перелік помилок із номерами рядків
/// (нумерація з 1).
({List<Workout> workouts, List<String> errors}) parseAll(List<String> lines) {
  final nextLineNumber = makeCounter();
  final results = lines
      .map((line) => (number: nextLineNumber(), result: parseLine(line)))
      .toList();

  final workouts = results.map((entry) => entry.result.value).nonNulls.toList();
  final errors = results
      .map((entry) {
        final error = entry.result.error;
        return error == null ? null : 'рядок ${entry.number}: $error';
      })
      .nonNulls
      .toList();

  return (workouts: workouts, errors: errors);
}

/// Приховує серійну частину всіх ідентифікаторів трекера в тексті [text].
///
/// Наприклад, `GRM-4821-7731` перетворюється на `GRM-****-7731`.
String maskDeviceIds(String text) => text.replaceAllMapped(
  deviceIdPattern,
  // replaceAllMapped оголошено для довільного Pattern, тому колбек отримує
  // базовий тип Match без доступу до іменованих груп. Перевірка `is`
  // промотує його до RegExpMatch без явного приведення типу.
  (match) => match is RegExpMatch
      ? '${match.namedGroup('vendor') ?? ''}-$maskPlaceholder-'
            '${match.namedGroup('tail') ?? ''}'
      : match[0] ?? '',
);
