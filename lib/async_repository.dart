/// Асинхронне сховище сутностей.
library;

import 'diary_entry.dart';

/// Асинхронне сховище сутностей, які вміють повідомляти власний
/// ідентифікатор.
///
/// Справжнього джерела даних поки немає, тому кожна операція імітує
/// звертання до нього затримкою [latency].
class AsyncRepository<T extends Identifiable>({
  /// Тривалість кожної операції.
  final Duration latency = const Duration(milliseconds: 300),
}) {
  /// Створює порожнє сховище.
  this;

  final Map<String, T> _items = {};

  /// Повертає сутність за ідентифікатором [id] або `null`.
  Future<T?> load(String id) async {
    await Future<void>.delayed(latency);
    return _items[id];
  }

  /// Повертає всі сутності сховища.
  Future<List<T>> loadAll() async {
    await Future<void>.delayed(latency);
    return List.unmodifiable(_items.values);
  }

  /// Зберігає [item]; сутність з тим самим ідентифікатором замінюється.
  Future<void> save(T item) async {
    await Future<void>.delayed(latency);
    _items[item.id] = item;
  }

  /// Видаляє сутність з ідентифікатором [id]; повертає, чи вона була.
  Future<bool> delete(String id) async {
    await Future<void>.delayed(latency);
    return _items.remove(id) != null;
  }
}
