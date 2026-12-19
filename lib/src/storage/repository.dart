/// Узагальнене сховище сутностей.
library;

import '../model/diary_entry.dart';

/// Сховище сутностей, які вміють повідомляти власний ідентифікатор.
///
/// Обмеження `T extends Identifiable` дає дві речі: усередині класу
/// компілятор знає, що кожен елемент має [Identifiable.id], а створити
/// сховище для типу без ідентифікатора (наприклад, `Repository<int>`)
/// неможливо — це помилка компіляції.
class Repository<T extends Identifiable> {
  final Map<String, T> _items = {};

  /// Кількість елементів у сховищі.
  int get length => _items.length;

  /// Усі елементи сховища в порядку додавання.
  Iterable<T> get all => _items.values;

  /// Додає [item]; елемент з тим самим ідентифікатором замінюється.
  void add(T item) => _items[item.id] = item;

  /// Додає всі елементи [items].
  void addAll(Iterable<T> items) => items.forEach(add);

  /// Знаходить елемент за ідентифікатором [id] або повертає `null`.
  T? findById(String id) => _items[id];

  /// Видаляє елемент з ідентифікатором [id]; повертає, чи він був.
  bool remove(String id) => _items.remove(id) != null;

  /// Повертає елементи, що задовольняють предикат [test].
  Iterable<T> where(bool Function(T item) test) => _items.values.where(test);
}
