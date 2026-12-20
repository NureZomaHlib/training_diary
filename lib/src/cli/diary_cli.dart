/// Консольний застосунок щоденника тренувань.
library;

import 'dart:io';

import 'package:args/command_runner.dart';

import '../storage/json_file_store.dart';
import 'commands.dart';

/// Успішне завершення.
const int exitSuccess = 0;

/// Команду викликано неправильно.
const int exitUsage = 64;

/// Вхідні дані некоректні.
const int exitDataError = 65;

/// Файл недоступний.
const int exitNoInput = 66;

/// Консольний застосунок: розбирає аргументи й виконує команду.
///
/// Потоки виводу передаються ззовні, тому застосунок можна перевірити в
/// тесті без справжньої консолі.
class DiaryCli({
  /// Потік для результатів.
  required final StringSink out,

  /// Потік для повідомлень про помилки.
  required final StringSink err,
}) {
  /// Створює застосунок, що пише в [out] і [err].
  this;

  /// Виконує команду, задану [arguments], і повертає код завершення.
  Future<int> run(List<String> arguments) async {
    final runner = _DiaryRunner(out)
      ..addCommand(ReportCommand(out))
      ..addCommand(ListCommand(out))
      ..addCommand(AddCommand(out))
      ..addCommand(ImportCommand(out, err));

    try {
      return await runner.run(arguments) ?? exitSuccess;
    } on UsageException catch (e) {
      err.writeln(e);
      return exitUsage;
    } on FormatException catch (e) {
      err.writeln('Некоректні дані: ${e.message}');
      return exitDataError;
    } on FileSystemException catch (e) {
      err.writeln('Файл недоступний: ${e.path} (${e.message})');
      return exitNoInput;
    }
  }
}

/// Набір команд, який друкує довідку в заданий потік.
class _DiaryRunner extends CommandRunner<int> {
  _DiaryRunner(this._out)
    : super('training_diary', 'Щоденник тренувань: облік і звіти.') {
    argParser.addOption(
      dataOption,
      abbr: 'd',
      help: 'Файл JSON з тренуваннями.',
      valueHelp: 'шлях',
      defaultsTo: defaultWorkoutsPath(),
    );
  }

  final StringSink _out;

  @override
  void printUsage() => _out.writeln(usage);
}
