import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:training_diary/training_diary.dart';

/// Порт сервісу за замовчуванням.
const String _defaultPort = '8080';

/// Точка входу HTTP-сервісу: запускає сервер і чекає на Ctrl+C.
Future<void> main(List<String> arguments) async {
  stdout.encoding = utf8;
  stderr.encoding = utf8;

  final parser = ArgParser()
    ..addOption('port', abbr: 'p', help: 'Порт.', defaultsTo: _defaultPort)
    ..addOption(
      'data',
      abbr: 'd',
      help: 'Файл JSON з тренуваннями.',
      defaultsTo: defaultWorkoutsPath(),
    )
    ..addFlag('help', abbr: 'h', help: 'Показати довідку.', negatable: false);

  try {
    final options = parser.parse(arguments);
    if (options.flag('help')) {
      stdout.writeln(parser.usage);
      return;
    }
    final port = int.parse(options.option('port') ?? _defaultPort);
    final store = openWorkoutStore(
      options.option('data') ?? defaultWorkoutsPath(),
    );
    // Сервіс не має автентифікації, тому доступний лише з цього комп'ютера.
    final server = await io.serve(
      buildDiaryHandler(store, log: stdout.writeln),
      InternetAddress.loopbackIPv4,
      port,
    );
    stdout.writeln('Сервіс працює: http://localhost:${server.port}/workouts');
    await ProcessSignal.sigint.watch().first;
    await server.close();
  } on FormatException catch (e) {
    stderr.writeln('Некоректні аргументи: ${e.message}\n${parser.usage}');
    exitCode = exitUsage;
  } on SocketException catch (e) {
    stderr.writeln('Не вдалося запустити сервіс: ${e.message}');
    exitCode = exitUnavailable;
  }
}
