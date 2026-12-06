/// Події щоденника тренувань і потоки на їх основі.
library;

import 'dart:async';

import 'goal.dart';
import 'workout.dart';

/// Подія щоденника тренувань.
sealed class const DiaryEvent() {
  /// Створює подію.
  this;
}

/// Подія: до щоденника додано тренування.
class const WorkoutLogged(
  /// Додане тренування.
  final Workout workout,
) extends DiaryEvent {
  /// Створює подію додавання тренування.
  this;
}

/// Подія: тренування видалено зі щоденника.
class const WorkoutRemoved(
  /// Ідентифікатор видаленого тренування.
  final String id,
) extends DiaryEvent {
  /// Створює подію видалення тренування.
  this;
}

/// Подія: досягнуто тренувальної цілі.
class const GoalAchieved(
  /// Досягнута ціль.
  final Goal goal,
) extends DiaryEvent {
  /// Створює подію досягнення цілі.
  this;
}

/// Повертає опис події [event] для виводу.
String describeEvent(DiaryEvent event) => switch (event) {
  WorkoutLogged(:final workout) => 'додано: ${workout.title}',
  WorkoutRemoved(:final id) => 'видалено: $id',
  GoalAchieved(:final goal) => 'ціль досягнуто: ${goal.title}',
};

/// Джерело подій щоденника на основі [StreamController].
///
/// За замовчуванням потік одноразової підписки: такий контролер буферизує
/// події, додані до появи слухача, і передає їх першому слухачеві. Якщо
/// [broadcast] дорівнює `true`, потік широкомовний: слухачів може бути
/// кілька, але події без слухачів губляться.
class DiaryEventSource({
  /// Чи має потік бути широкомовним.
  final bool broadcast = false,
}) {
  /// Створює джерело подій.
  this;

  final StreamController<DiaryEvent> _controller = broadcast
      ? StreamController<DiaryEvent>.broadcast()
      : StreamController<DiaryEvent>();

  /// Потік подій щоденника.
  Stream<DiaryEvent> get events => _controller.stream;

  /// Чи має потік слухача.
  bool get hasListener => _controller.hasListener;

  /// Додає подію [event] до потоку.
  void add(DiaryEvent event) => _controller.add(event);

  /// Додає до потоку помилку [error].
  void addError(Object error) => _controller.addError(error);

  /// Закриває потік; після цього слухачі отримують подію завершення.
  ///
  /// Незакритий контролер разом із підписаними на нього слухачами
  /// залишається в пам'яті, тому джерело треба закривати явно.
  Future<void> close() => _controller.close();
}

/// Будує конвеєр над потоком подій [events]: відбирає додані довгі
/// тренування, перетворює їх на підписи з дистанцією й бере перші [limit].
Stream<String> longWorkoutLabels(Stream<DiaryEvent> events, {int limit = 3}) =>
    events
        .where(
          (event) => event is WorkoutLogged && event.workout.isLongDistance,
        )
        .map(
          (event) => switch (event) {
            WorkoutLogged(:final workout) => workout.distanceLabel,
            _ => '',
          },
        )
        .take(limit);
