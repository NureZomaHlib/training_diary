/// Консольний застосунок щоденника тренувань.
library;

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:http/http.dart' as http;

import '../network/weather_client.dart';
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

/// Зовнішній сервіс недоступний.
const int exitUnavailable = 69;

/// Консольний застосунок: розбирає аргументи й виконує команду.
///
/// Потоки виводу та HTTP-клієнт передаються ззовні, тому застосунок можна
/// перевірити в тесті без справжньої консолі й мережі.
class DiaryCli({
  /// Потік для результатів.
  required final StringSink out,

  /// Потік для повідомлень про помилки.
  required final StringSink err,

  /// Створює HTTP-клієнт для команд, яким потрібна мережа.
  final http.Client Function() createClient = http.Client.new,
}) {
  /// Створює застосунок, що пише в [out] і [err].
  this;

  /// Виконує команду, задану [arguments], і повертає код завершення.
  Future<int> run(List<String> arguments) async {
    final runner = _DiaryRunner(out)
      ..addCommand(ReportCommand(out))
      ..addCommand(ListCommand(out))
      ..addCommand(AddCommand(out))
      ..addCommand(ImportCommand(out, err))
      ..addCommand(WeatherCommand(out, createClient));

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
    } on WeatherException catch (e) {
      err.writeln('Погоду не отримано: $e');
      return exitUnavailable;
    }
  }
}

/// Набір команд, який друкує довідку в заданий потік.
class _DiaryRunner extends CommandRunner<int> {
  _DiaryRunner(this._out)
    : super('training_diary', 'Щоденник тренувань: облік, звіти й погода.') {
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
