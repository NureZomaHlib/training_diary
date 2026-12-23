/// HTTP-сервіс щоденника тренувань.
library;

import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../model/workout.dart';
import '../processing/validation.dart';
import '../processing/workout_filter.dart';
import '../storage/entity_store.dart';
import 'json_response.dart';
import 'middleware.dart';

/// Збирає повний обробник сервісу: журналювання, обробка збоїв, маршрути.
Handler buildDiaryHandler(
  EntityStore<Workout> store, {
  void Function(String message) log = print,
}) => const Pipeline()
    .addMiddleware(logRequestsTo(log))
    .addMiddleware(handleStorageErrors(log))
    .addHandler(WorkoutApi(store).router.call);

/// Маршрути для роботи з тренуваннями.
class WorkoutApi(
  /// Сховище тренувань.
  final EntityStore<Workout> store,
) {
  /// Створює маршрути над сховищем [store].
  this;

  /// Маршрутизатор сервісу.
  Router get router =>
      Router(
          notFoundHandler: (_) =>
              errorResponse(HttpStatus.notFound, 'маршрут не знайдено'),
        )
        ..get('/workouts', _list)
        ..get('/workouts/<id>', _find)
        ..post('/workouts', _create);

  /// `GET /workouts` — перелік тренувань, відібраних за параметрами запиту.
  Future<Response> _list(Request request) async {
    final WorkoutFilter filter;
    try {
      filter = WorkoutFilter.parse(request.url.queryParameters);
    } on FormatException catch (e) {
      return errorResponse(HttpStatus.badRequest, e.message);
    }
    final workouts = await store.loadAll();
    return jsonResponse(
      HttpStatus.ok,
      workouts.where(filter.matches).map((w) => w.toJson()).toList(),
    );
  }

  /// `GET /workouts/<id>` — одне тренування або 404.
  Future<Response> _find(Request request, String id) async {
    final workout = await store.load(id);
    return workout == null
        ? errorResponse(HttpStatus.notFound, 'тренування «$id» не знайдено')
        : jsonResponse(HttpStatus.ok, workout.toJson());
  }

  /// `POST /workouts` — нове тренування: 201, 400 для некоректного тіла,
  /// 409, якщо таке тренування вже є.
  Future<Response> _create(Request request) async {
    final Workout workout;
    try {
      final Object? decoded = jsonDecode(await request.readAsString());
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('очікувався об\'єкт JSON');
      }
      workout = Workout.fromJson(decoded);
    } on FormatException catch (e) {
      return errorResponse(
        HttpStatus.badRequest,
        'некоректне тіло запиту: ${e.message}',
      );
    }

    final issues = validateWorkout(workout);
    if (issues.isNotEmpty) {
      return errorResponse(HttpStatus.badRequest, issues.join('; '));
    }
    if (!await store.insert(workout)) {
      return errorResponse(
        HttpStatus.conflict,
        'тренування «${workout.id}» вже існує',
      );
    }
    return jsonResponse(
      HttpStatus.created,
      workout.toJson(),
      headers: {'location': '/workouts/${workout.id}'},
    );
  }
}
