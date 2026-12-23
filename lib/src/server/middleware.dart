/// Проміжні обробники HTTP-сервісу.
library;

import 'dart:io';

import 'package:shelf/shelf.dart';

import 'json_response.dart';

/// Журналює кожен запит: метод, шлях, код відповіді й тривалість.
Middleware logRequestsTo(void Function(String message) log) =>
    (inner) => (request) async {
      final stopwatch = Stopwatch()..start();
      final response = await inner(request);
      log(
        '${request.method} ${request.requestedUri.path} → '
        '${response.statusCode} (${stopwatch.elapsedMilliseconds} мс)',
      );
      return response;
    };

/// Перетворює збій сховища на відповідь 500 у форматі JSON.
///
/// Подробиці потрапляють лише до журналу [log]: клієнтові не слід знати
/// про шляхи до файлів сервера.
Middleware handleStorageErrors(void Function(String message) log) =>
    (inner) => (request) async {
      try {
        return await inner(request);
      } on FileSystemException catch (e) {
        log('Збій сховища: $e');
      } on FormatException catch (e) {
        log('Пошкоджене сховище: ${e.message}');
      }
      return errorResponse(
        HttpStatus.internalServerError,
        'внутрішня помилка сервісу',
      );
    };
