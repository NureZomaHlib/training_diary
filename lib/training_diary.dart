/// Щоденник тренувань: консольний застосунок і HTTP-сервіс.
///
/// Це фасад пакета: він лише реекспортує реалізацію з `lib/src/`.
/// Консольний застосунок починається з [DiaryCli], HTTP-сервіс — з
/// [buildDiaryHandler]; обидва працюють зі сховищем [EntityStore].
library;

export 'src/cli/diary_cli.dart';
export 'src/core/constants.dart';
export 'src/core/date_extensions.dart';
export 'src/core/field_parsers.dart';
export 'src/data/data.dart';
export 'src/model/activity_type.dart';
export 'src/model/diary_entry.dart';
export 'src/model/diary_events.dart';
export 'src/model/goal.dart';
export 'src/model/workout.dart';
export 'src/network/weather_client.dart';
export 'src/processing/analytics.dart';
export 'src/processing/heart_rate_simulation.dart';
export 'src/processing/parsing.dart';
export 'src/processing/report.dart';
export 'src/processing/validation.dart';
export 'src/processing/workout_filter.dart';
export 'src/server/json_response.dart';
export 'src/server/middleware.dart';
export 'src/server/workout_api.dart';
export 'src/storage/async_repository.dart';
export 'src/storage/entity_store.dart';
export 'src/storage/json_file_store.dart';
export 'src/storage/repository.dart';
export 'src/storage/workout_file_reader.dart';
