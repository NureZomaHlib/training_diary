/// Методи розширення для дат.
library;

import 'constants.dart';

/// Операції з датами, потрібні щоденнику тренувань.
///
/// Замінюють функції `formatDateShort` і `ageInDays` з лабораторної
/// роботи 1: виклик `date.isoDate` читається природніше за
/// `formatDateShort(date)`.
extension DiaryDate on DateTime {
  /// Дата у форматі `yyyy-MM-dd`.
  String get isoDate {
    final month = this.month.toString().padLeft(twoDigits, '0');
    final day = this.day.toString().padLeft(twoDigits, '0');
    return '$year-$month-$day';
  }

  /// Та сама дата без часу доби.
  DateTime get dateOnly => DateTime(year, month, day);

  /// Кількість календарних днів від цієї дати до [other].
  int daysUntil(DateTime other) => other.dateOnly.difference(dateOnly).inDays;
}
