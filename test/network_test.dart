import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

/// Відповідь Open-Meteo за один день.
final String _weatherBody = jsonEncode({
  'daily': {
    'time': ['2026-11-12'],
    'temperature_2m_max': [5.7],
    'temperature_2m_min': [3],
    'precipitation_sum': [0.1],
  },
});

void main() {
  final date = DateTime(2026, 11, 12);

  /// Запитує погоду через підмінену мережу.
  Future<DailyWeather> fetch(MockClientHandler handler) => WeatherClient(
    MockClient(handler),
    timeout: const Duration(milliseconds: 50),
  ).fetchDaily(date);

  group('WeatherClient', () {
    test('перетворює відповідь на модель і передає дату в запиті', () async {
      late Uri requested;
      final weather = await fetch((request) async {
        requested = request.url;
        return http.Response(_weatherBody, HttpStatus.ok);
      });
      expect(requested.queryParameters['start_date'], '2026-11-12');
      expect(weather.date, date);
      expect(weather.minTemperature, closeTo(3, 1e-9));
      expect(weather.maxTemperature, closeTo(5.7, 1e-9));
    });

    test('рівень 1: відсутність з\'єднання', () async {
      await expectLater(
        fetch((_) => throw const SocketException('no route')),
        throwsA(isA<WeatherConnectionException>()),
      );
      await expectLater(
        fetch((_) => throw http.ClientException('refused')),
        throwsA(isA<WeatherConnectionException>()),
      );
    });

    test('рівень 1: сервер не відповів вчасно', () async {
      await expectLater(
        fetch((_) => Completer<http.Response>().future),
        throwsA(isA<WeatherConnectionException>()),
      );
    });

    test('рівень 2: код відповіді не 2xx', () async {
      await expectLater(
        fetch((_) async => http.Response('', HttpStatus.badGateway)),
        throwsA(
          isA<WeatherStatusException>().having(
            (e) => e.statusCode,
            'statusCode',
            HttpStatus.badGateway,
          ),
        ),
      );
    });

    test('рівень 3: некоректне тіло відповіді', () async {
      for (final body in ['<html>', '[]', '{"daily": {}}']) {
        await expectLater(
          fetch((_) async => http.Response(body, HttpStatus.ok)),
          throwsA(isA<WeatherFormatException>()),
          reason: body,
        );
      }
    });
  });
}
