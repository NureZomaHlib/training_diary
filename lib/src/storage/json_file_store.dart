/// Сховище сутностей у файлі формату JSON.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../model/diary_entry.dart';
import '../model/workout.dart';
import 'entity_store.dart';

/// Каталог, у якому за замовчуванням лежать дані щоденника.
const String dataDirectory = 'data';

/// Ім'я файлу з тренуваннями.
const String workoutsFileName = 'workouts.json';

/// Шлях до файлу з тренуваннями за замовчуванням.
String defaultWorkoutsPath() => p.join(dataDirectory, workoutsFileName);

/// Відкриває сховище тренувань у файлі [path].
JsonFileStore<Workout> openWorkoutStore(String path) => JsonFileStore(
  path: path,
  toJson: (workout) => workout.toJson(),
  fromJson: Workout.fromJson,
);

/// Сховище, яке тримає сутності в одному файлі як масив JSON-об'єктів.
class JsonFileStore<T extends Identifiable>({
  /// Шлях до файлу з даними.
  required final String path,

  /// Перетворює сутність на JSON-об'єкт.
  required final Map<String, Object?> Function(T item) toJson,

  /// Відновлює сутність із JSON-об'єкта.
  required final T Function(Map<String, Object?> json) fromJson,
}) implements EntityStore<T> {
  /// Створює сховище у файлі [path]; сам файл з'явиться під час першого
  /// збереження.
  this;

  /// Завершення останньої поставленої в чергу зміни файлу.
  Future<void> _lastChange = Future.value();

  @override
  Future<List<T>> loadAll() async => (await _read()).values.toList();

  @override
  Future<T?> load(String id) async => (await _read())[id];

  @override
  Future<void> save(T item) => saveAll([item]);

  /// Зберігає всі [items] за один запис файлу.
  Future<void> saveAll(Iterable<T> items) => _change((stored) {
    for (final item in items) {
      stored[item.id] = item;
    }
    return true;
  });

  @override
  Future<bool> insert(T item) => _change((stored) {
    if (stored.containsKey(item.id)) return false;
    stored[item.id] = item;
    return true;
  });

  @override
  Future<bool> delete(String id) =>
      _change((stored) => stored.remove(id) != null);

  /// Застосовує [update] до вмісту файлу й записує його, якщо [update]
  /// повернув `true`.
  ///
  /// Зміни виконуються строго по черзі. Інакше два одночасні запити
  /// прочитали б той самий вміст, і другий запис стер би зміни першого.
  Future<bool> _change(bool Function(Map<String, T> stored) update) {
    final result = _lastChange.then((_) async {
      final stored = await _read();
      final changed = update(stored);
      if (changed) await _write(stored.values);
      return changed;
    });
    // Невдала зміна не повинна зупиняти наступні: свою помилку отримає
    // той, хто чекає на result.
    _lastChange = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  /// Читає файл; відсутній файл означає порожнє сховище.
  Future<Map<String, T>> _read() async {
    final file = File(path);
    if (!file.existsSync()) return {};

    final Object? decoded = jsonDecode(await file.readAsString());
    if (decoded is! List<Object?>) {
      throw FormatException('у файлі $path очікувався масив JSON');
    }
    final items = decoded.map(
      (entry) => entry is Map<String, Object?>
          ? fromJson(entry)
          : throw FormatException('у файлі $path є запис, що не є об\'єктом'),
    );
    return {for (final item in items) item.id: item};
  }

  /// Записує [items] через тимчасовий файл, щоб збій посеред запису не
  /// зіпсував наявні дані.
  Future<void> _write(Iterable<T> items) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final text = const JsonEncoder.withIndent('  ')
        .convert(items.map(toJson).toList());
    final temporary = await File('$path.tmp').writeAsString('$text\n');
    await temporary.rename(path);
  }
}
