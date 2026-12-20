import 'dart:convert';
import 'dart:io';

import 'package:training_diary/training_diary.dart';

/// Точка входу консольного застосунку.
Future<void> main(List<String> arguments) async {
  // У Windows потоки виводу за замовчуванням мають системне кодування.
  stdout.encoding = utf8;
  stderr.encoding = utf8;
  exitCode = await DiaryCli(out: stdout, err: stderr).run(arguments);
}
