/// Базові типи записів щоденника.
library;

import '../core/constants.dart';

/// Сутність, яка має унікальний ідентифікатор.
abstract interface class Identifiable {
  /// Унікальний ідентифікатор сутності.
  String get id;
}

/// Запис щоденника: тренування або тренувальна ціль.
///
/// Від цього класу відходять дві гілки ієрархії — [Workout] і `Goal`.
abstract class DiaryEntry implements Identifiable {
  /// Конструктор для підкласів.
  const DiaryEntry();

  /// Короткий заголовок запису для звіту.
  String get title;
}

/// Поведінка записів щоденника, які мають дистанцію.
///
/// Підмішується до тренування й до цілі за дистанцією — класів із різних
/// гілок ієрархії [DiaryEntry]. Обмеження `on DiaryEntry` дозволяє
/// підмішувати домішку лише до записів щоденника й водночас дає доступ до
/// їхнього [DiaryEntry.title].
mixin DistanceMeasured on DiaryEntry {
  /// Дистанція, км.
  double get distanceKm;

  /// Дистанція у форматі «12.5 км».
  String get formattedDistance =>
      '${distanceKm.toStringAsFixed(fractionDigits)} км';

  /// Чи є дистанція довгою (не менше [longDistanceKm]).
  bool get isLongDistance => distanceKm >= longDistanceKm;

  /// Підпис у форматі «заголовок — дистанція».
  String get distanceLabel => '$title — $formattedDistance';
}
