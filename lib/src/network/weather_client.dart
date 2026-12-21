/// Клієнт зовнішнього REST API з архівом погоди.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/date_extensions.dart';

/// Адреса архіву погоди Open-Meteo; ключ автентифікації не потрібен.
final Uri _archiveUri = Uri.https('archive-api.open-meteo.com', '/v1/archive');

/// Широта Харкова, для якого за замовчуванням запитується погода.
const double defaultLatitude = 49.99;

/// Довгота Харкова, для якого за замовчуванням запитується погода.
const double defaultLongitude = 36.23;

/// Погода за один день.
class const DailyWeather({
  /// Дата.
  required final DateTime date,

  /// Мінімальна температура, °C.
  required final double minTemperature,

  /// Максимальна температура, °C.
  required final double maxTemperature,

  /// Кількість опадів, мм.
  required final double precipitation,
}) {
  /// Створює погоду за один день.
  this;

  /// Відновлює погоду з відповіді Open-Meteo.
  ///
  /// Сервіс повертає масиви значень за днями; запитується один день, тому
  /// береться перший елемент кожного масиву. Кидає [FormatException], якщо
  /// відповідь має іншу будову.
  factory DailyWeather.fromJson(Map<String, Object?> json) {
    if (json case {
      'daily': {
        'time': [final String time, ...],
        'temperature_2m_min': [final num min, ...],
        'temperature_2m_max': [final num max, ...],
        'precipitation_sum': [final num precipitation, ...],
      },
    }) {
      return DailyWeather(
        date: DateTime.parse(time),
        minTemperature: min.toDouble(),
        maxTemperature: max.toDouble(),
        precipitation: precipitation.toDouble(),
      );
    }
    throw const FormatException('у відповіді немає погоди за день');
  }

  @override
  String toString() =>
      '$minTemperature…$maxTemperature °C, '
      'опади $precipitation мм';
}

/// Відмова під час отримання погоди.
///
/// Підтипи відповідають трьом рівням відмов мережевої взаємодії.
sealed class const WeatherException(
  /// Опис відмови.
  final String message,
) implements Exception {
  /// Створює відмову з описом [message].
  this;

  @override
  String toString() => message;
}

/// Рівень 1: сервер недосяжний — немає з'єднання або минув час очікування.
class const WeatherConnectionException(super.message) extends WeatherException {
  /// Створює відмову з'єднання.
  this;
}

/// Рівень 2: сервер відповів кодом, відмінним від 2xx.
class const WeatherStatusException(
  super.message, {

  /// Код відповіді сервера.
  required final int statusCode,
}) extends WeatherException {
  /// Створює відмову з кодом відповіді [statusCode].
  this;
}

/// Рівень 3: тіло відповіді не вдалося розібрати.
class const WeatherFormatException(super.message) extends WeatherException {
  /// Створює відмову через некоректне тіло відповіді.
  this;
}

/// Клієнт архіву погоди.
///
/// HTTP-клієнт передається ззовні: так його можна підмінити в тесті, а
/// для кількох запитів використовується одне з'єднання. Закриває клієнт
/// той, хто його створив.
class WeatherClient(
  /// Клієнт, через який виконуються запити.
  final http.Client client, {

  /// Найдовший час очікування відповіді.
  final Duration timeout = const Duration(seconds: 10),
}) {
  /// Створює клієнт архіву погоди.
  this;

  /// Отримує погоду за [date] у точці з координатами [latitude] і
  /// [longitude].
  ///
  /// Кидає один із підтипів [WeatherException].
  Future<DailyWeather> fetchDaily(
    DateTime date, {
    double latitude = defaultLatitude,
    double longitude = defaultLongitude,
  }) async {
    final uri = _archiveUri.replace(
      queryParameters: {
        'latitude': '$latitude',
        'longitude': '$longitude',
        'start_date': date.isoDate,
        'end_date': date.isoDate,
        'daily': 'temperature_2m_max,temperature_2m_min,precipitation_sum',
        'timezone': 'auto',
      },
    );

    final http.Response response;
    try {
      response = await client.get(uri).timeout(timeout);
    } on SocketException catch (e) {
      throw WeatherConnectionException('немає з\'єднання: ${e.message}');
    } on http.ClientException catch (e) {
      throw WeatherConnectionException('немає з\'єднання: ${e.message}');
    } on TimeoutException {
      throw WeatherConnectionException(
        'сервер не відповів за ${timeout.inSeconds} с',
      );
    }

    // Завершення await означає лише, що відповідь отримано.
    final code = response.statusCode;
    if (code < HttpStatus.ok || code >= HttpStatus.multipleChoices) {
      throw WeatherStatusException(
        'сервер відповів кодом $code',
        statusCode: code,
      );
    }

    try {
      final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('очікувався об\'єкт JSON');
      }
      return DailyWeather.fromJson(decoded);
    } on FormatException catch (e) {
      throw WeatherFormatException('некоректна відповідь: ${e.message}');
    }
  }
}
