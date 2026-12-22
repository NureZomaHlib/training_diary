/// Відповіді HTTP-сервісу у форматі JSON.
library;

import 'dart:convert';

import 'package:shelf/shelf.dart';

/// Тип вмісту всіх відповідей сервісу.
const String jsonContentType = 'application/json; charset=utf-8';

/// Створює відповідь з кодом [status] і тілом [body] у форматі JSON.
Response jsonResponse(
  int status,
  Object? body, {
  Map<String, String> headers = const {},
}) => Response(
  status,
  body: jsonEncode(body),
  encoding: utf8,
  headers: {'content-type': jsonContentType, ...headers},
);

/// Створює відповідь про помилку з кодом [status] та описом [message].
Response errorResponse(int status, String message) =>
    jsonResponse(status, {'error': message});
