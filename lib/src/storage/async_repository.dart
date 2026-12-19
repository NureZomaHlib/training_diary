/// Асинхронне сховище сутностей.
library;

import '../model/diary_entry.dart';

/// Помилка асинхронного сховища.
class const StorageException(
  /// Опис помилки.
  final String message, {

  /// Ідентифікатор сутності, з якою сталася помилка.
  final String? id,
}) implements Exception {
  /// Створює помилку сховища з описом [message].
  this;

  @override
  String toString() =>
      'StorageException: $message${id == null ? '' : ' (id: $id)'}';
}

/// Асинхронне сховище сутностей, які вміють повідомляти власний
/// ідентифікатор.
///
/// Справжнього джерела даних поки немає, тому кожна операція імітує
/// звертання до нього затримкою [latency]. Для сутностей з ідентифікаторами
/// з [failingIds] операції завершуються помилкою [StorageException] — так
/// можна перевірити обробку помилок.
class AsyncRepository<T extends Identifiable>({
  /// Тривалість кожної операції.
  final Duration latency = const Duration(milliseconds: 300),

  /// Ідентифікатори, операції з якими завершуються помилкою.
  final Set<String> failingIds = const {},
}) {
  /// Створює порожнє сховище.
  this;

  final Map<String, T> _items = {};

  /// Кількість сутностей у сховищі на цей момент.
  ///
  /// Синхронний гетер: показує стан без очікування, тому з ним видно, чи
  /// встигла завершитися операція, запущена без `await`.
  int get size => _items.length;

  /// Повертає сутність за ідентифікатором [id] або `null`.
  Future<T?> load(String id) async {
    await _simulateAccess(id);
    return _items[id];
  }

  /// Повертає всі сутності сховища.
  Future<List<T>> loadAll() async {
    await Future<void>.delayed(latency);
    return List.unmodifiable(_items.values);
  }

  /// Зберігає [item]; сутність з тим самим ідентифікатором замінюється.
  Future<void> save(T item) async {
    await _simulateAccess(item.id);
    _items[item.id] = item;
  }

  /// Видаляє сутність з ідентифікатором [id]; повертає, чи вона була.
  Future<bool> delete(String id) async {
    await _simulateAccess(id);
    return _items.remove(id) != null;
  }

  /// Видає сутності по одній у міру «надходження» з інтервалом [interval].
  ///
  /// Генератор `async*` лінивий: його тіло починає виконуватися лише після
  /// підписки на потік. Щоб це було видно, на початку тіла викликається
  /// [log], якщо його передано.
  Stream<T> watchAll({
    Duration interval = const Duration(milliseconds: 100),
    void Function(String message)? log,
  }) async* {
    log?.call('watchAll: тіло генератора почало виконуватися');
    for (final item in [..._items.values]) {
      await Future<void>.delayed(interval);
      yield item;
    }
  }

  /// Імітує звертання до джерела даних для сутності [id].
  Future<void> _simulateAccess(String id) async {
    await Future<void>.delayed(latency);
    if (failingIds.contains(id)) {
      throw StorageException('джерело даних недоступне', id: id);
    }
  }
}
