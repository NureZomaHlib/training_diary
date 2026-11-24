/// Тренувальні цілі — запечатана ієрархія.
library;

import 'activity_type.dart';
import 'analytics.dart';
import 'constants.dart';
import 'diary_entry.dart';
import 'workout.dart';

/// Тренувальна ціль.
///
/// Клас запечатаний (`sealed`): усі підтипи оголошено в цьому файлі, тому
/// `switch` за ціллю без гілки `default` компілятор перевіряє на
/// вичерпність.
sealed class Goal extends DiaryEntry {
  /// Створює ціль з ідентифікатором [id].
  const Goal(this.id);

  /// Унікальний ідентифікатор цілі.
  @override
  final String id;

  /// Частка виконання цілі за тренуваннями [workouts], від 0 до 1.
  double progress(Iterable<Workout> workouts);

  /// Чи досягнуто цілі за тренуваннями [workouts].
  bool isAchievedBy(Iterable<Workout> workouts) => progress(workouts) >= 1;
}

/// Ціль: подолати сумарну дистанцію, за потреби — певним видом активності.
class DistanceGoal extends Goal with DistanceMeasured {
  /// Створює ціль за дистанцією.
  const DistanceGoal(super.id, this.distanceKm, {this.activity});

  /// Цільова сумарна дистанція, км.
  @override
  final double distanceKm;

  /// Вид активності, що враховується; `null` — усі види.
  final ActivityType? activity;

  @override
  String get title => switch (activity) {
    final kind? => 'Подолати $formattedDistance (${kind.label})',
    null => 'Подолати $formattedDistance',
  };

  @override
  double progress(Iterable<Workout> workouts) {
    final kind = activity;
    final counted = kind == null ? workouts : workouts.where(byActivity(kind));
    return (totalDistance(counted) / distanceKm).clamp(0, 1);
  }
}

/// Ціль: набрати сумарний час тренувань.
class DurationGoal extends Goal {
  /// Створює ціль за часом.
  const DurationGoal(super.id, this.target);

  /// Цільовий сумарний час тренувань.
  final Duration target;

  @override
  String get title => 'Тренуватися ${target.inHours} год';

  @override
  double progress(Iterable<Workout> workouts) =>
      (totalDuration(workouts).inMinutes / target.inMinutes).clamp(0, 1);
}

/// Ціль: провести задану кількість тренувань із самопочуттям не нижче
/// заданого.
class FrequencyGoal extends Goal {
  /// Створює ціль за регулярністю.
  const FrequencyGoal(
    super.id,
    this.sessions, {
    this.minWellbeing = goodWellbeing,
  });

  /// Цільова кількість тренувань.
  final int sessions;

  /// Мінімальне самопочуття, з яким тренування зараховується.
  final int minWellbeing;

  @override
  String get title =>
      'Провести $sessions тренувань із самопочуттям ≥ $minWellbeing';

  @override
  double progress(Iterable<Workout> workouts) =>
      (workouts.where((w) => w.wellbeing >= minWellbeing).length / sessions)
          .clamp(0, 1);
}

/// Повертає вид цілі [goal] для звіту.
///
/// `switch`-вираз не має гілки `default`: оскільки [Goal] запечатаний,
/// компілятор сам перевіряє, що враховано всі підтипи. Гілка з охоронцем
/// `when` виділяє довгі цілі за дистанцією.
String goalKind(Goal goal) => switch (goal) {
  DistanceGoal(:final distanceKm) when distanceKm >= longGoalDistanceKm =>
    'дистанція (довга)',
  DistanceGoal() => 'дистанція',
  DurationGoal() => 'час',
  FrequencyGoal() => 'регулярність',
};
