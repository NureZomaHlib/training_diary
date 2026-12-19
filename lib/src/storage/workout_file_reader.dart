/// Потокове читання тренувань із текстового файлу.
library;

import 'dart:convert';
import 'dart:io';

import '../processing/parsing.dart';

/// Результат розбору рядка файлу разом із номером цього рядка.
typedef NumberedResult = ({int line, ParseResult result});

/// Читає тренування з CSV-файлу [path] рядок за рядком.
///
/// Файл не завантажується в пам'ять цілком: `openRead` видає його шматками,
/// `utf8.decoder` перетворює байти на текст, а [LineSplitter] збирає рядки.
/// Порожні рядки пропускаються, але враховуються в нумерації.
Stream<NumberedResult> readWorkoutFile(String path) async* {
  final lines = File(path)
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter());

  final nextLineNumber = makeCounter();
  await for (final line in lines) {
    final number = nextLineNumber();
    if (line.trim().isEmpty) continue;
    yield (line: number, result: parseLine(line));
  }
}
