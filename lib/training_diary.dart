/// Щоденник тренувань: розбір, перевірка та агрегація записів.
///
/// З лабораторної роботи 2 предметна область подана об'єктною моделлю:
/// тренування — незмінний клас [Workout], вид активності — перелічення
/// [ActivityType]. Функції розбору й агрегації працюють з об'єктами.
///
/// З лабораторної роботи 3 додано асинхронне сховище [AsyncRepository],
/// потік подій щоденника [DiaryEventSource] і важке обчислення, яке
/// виконується в окремому ізоляті.
library;

export 'activity_type.dart';
export 'analytics.dart';
export 'async_repository.dart';
export 'constants.dart';
export 'data.dart';
export 'date_extensions.dart';
export 'diary_entry.dart';
export 'diary_events.dart';
export 'field_parsers.dart';
export 'goal.dart';
export 'heart_rate_simulation.dart';
export 'parsing.dart';
export 'report.dart';
export 'repository.dart';
export 'validation.dart';
export 'workout.dart';
