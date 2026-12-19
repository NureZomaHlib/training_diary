/// Асинхронне сховище сутностей.
library;

import '../model/diary_entry.dart';
import 'entity_store.dart';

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

/// Асинхронне сховище сутностей у пам'яті.
///
/// Кожна операція імітує звертання до джерела даних затримкою [latency].
/// Справжні дані зберігає файлове сховище, а це потрібне для демонстрацій
/// і тестів. Для сутностей з ідентифікаторами
/// з [failingIds] операції завершуються помилкою [StorageException] — так
/// можна перевірити обробку помилок.
class AsyncRepository<T extends Identifiable>({
  /// Тривалість кожної операції.
  final Duration latency = const Duration(milliseconds: 300),

  /// Ідентифікатори, операції з якими завершуються помилкою.
  final Set<String> failingIds = const {},
}) implements EntityStore<T> {
  /// Створює порожнє сховище.
  this;

  final Map<String, T> _items = {};

  /// Кількість сутностей у сховищі на цей момент.
  ///
  /// Синхронний гетер: показує стан без очікування, тому з ним видно, чи
  /// встигла завершитися операція, запущена без `await`.
  int get size => _items.length;

  @override
  Future<T?> load(String id) async {
    await _simulateAccess(id);
    return _items[id];
  }

  @override
  Future<List<T>> loadAll() async {
    await Future<void>.delayed(latency);
    return List.unmodifiable(_items.values);
  }

  @override
  Future<void> save(T item) async {
    await _simulateAccess(item.id);
    _items[item.id] = item;
  }

  @override
  Future<bool> insert(T item) async {
    await _simulateAccess(item.id);
    if (_items.containsKey(item.id)) return false;
    _items[item.id] = item;
    return true;
  }

  @override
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
