/// Команди консольного застосунку.
library;

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../data/data.dart';
import '../model/activity_type.dart';
import '../model/workout.dart';
import '../network/weather_client.dart';
import '../processing/analytics.dart';
import '../processing/report.dart';
import '../processing/validation.dart';
import '../processing/workout_filter.dart';
import '../storage/json_file_store.dart';
import '../storage/workout_file_reader.dart';

/// Назва глобальної опції зі шляхом до файлу даних.
const String dataOption = 'data';

/// Критерії сортування команди `list`.
const Map<String, WorkoutComparator> _sortCriteria = {
  'date': compareByDate,
  'distance': compareByDistance,
  'duration': compareByDuration,
};

/// Спільна основа команд щоденника.
abstract class DiaryCommand extends Command<int> {
  /// Створює команду, що друкує результат у [out].
  DiaryCommand(this.out);

  /// Потік для результатів.
  final StringSink out;

  /// Розібрані опції команди.
  ArgResults get options =>
      argResults ?? (throw StateError('команду ще не запущено'));

  /// Сховище у файлі, заданому глобальною опцією `--data`.
  JsonFileStore<Workout> openStore() => openWorkoutStore(
    globalResults?.option(dataOption) ?? defaultWorkoutsPath(),
  );

  /// Розбирає опцію [name] як додатне ціле число.
  int positiveInt(String name) {
    final value = int.tryParse(options.option(name) ?? '');
    if (value == null || value <= 0) {
      usageException('Опція --$name має бути додатним цілим числом.');
    }
    return value;
  }

  @override
  void printUsage() => out.writeln(usage);
}

/// Команда `report`: зведений звіт і прогрес цілей.
class ReportCommand extends DiaryCommand {
  /// Створює команду звіту.
  ReportCommand(super.out) {
    argParser
      ..addOption(
        'top',
        abbr: 't',
        help: 'Скільки найдовших тренувань показати.',
        defaultsTo: '3',
      )
      ..addFlag(
        'ascending',
        abbr: 'a',
        help: 'Хронологія від старих до нових.',
        negatable: false,
      );
  }

  @override
  String get name => 'report';

  @override
  String get description => 'Показати звіт за тренуваннями та прогрес цілей.';

  @override
  Future<int> run() async {
    final topCount = positiveInt('top');
    final workouts = await openStore().loadAll();
    out
      ..writeln(
        buildReport(
          workouts,
          topCount: topCount,
          ascending: options.flag('ascending'),
        ),
      )
      ..write(buildGoalsReport(trainingGoals, workouts));
    return 0;
  }
}

/// Команда `list`: перелік тренувань із відбором і сортуванням.
class ListCommand extends DiaryCommand {
  /// Створює команду переліку.
  ListCommand(super.out) {
    argParser
      ..addOption(
        'activity',
        help: 'Лише цей вид активності.',
        allowed: ActivityType.values.map((type) => type.name),
      )
      ..addOption('min-distance', help: 'Найменша дистанція, км.')
      ..addOption('from', help: 'Найраніша дата (рррр-мм-дд).')
      ..addOption('to', help: 'Найпізніша дата (рррр-мм-дд).')
      ..addOption(
        'sort',
        help: 'Критерій сортування.',
        allowed: _sortCriteria.keys,
        defaultsTo: 'date',
      )
      ..addFlag('descending', help: 'Від більшого до меншого.');
  }

  @override
  String get name => 'list';

  @override
  String get description => 'Показати тренування за умовами відбору.';

  @override
  Future<int> run() async {
    final filter = WorkoutFilter.parse({
      'activity': ?options.option('activity'),
      'minDistance': ?options.option('min-distance'),
      'from': ?options.option('from'),
      'to': ?options.option('to'),
    });
    final workouts = await openStore().loadAll();
    final found = sortWorkouts(
      workouts.where(filter.matches),
      by: _sortCriteria[options.option('sort')] ?? compareByDate,
      ascending: !options.flag('descending'),
    );
    found.map(formatWorkout).forEach(out.writeln);
    out.writeln('Знайдено тренувань: ${found.length}');
    return 0;
  }
}

/// Команда `add`: додати одне тренування.
class AddCommand extends DiaryCommand {
  /// Створює команду додавання.
  AddCommand(super.out) {
    argParser
      ..addOption('date', help: 'Дата (рррр-мм-дд).', mandatory: true)
      ..addOption(
        'activity',
        help: 'Вид активності.',
        allowed: ActivityType.values.map((type) => type.name),
        mandatory: true,
      )
      ..addOption('duration', help: 'Тривалість (г:хх).', mandatory: true)
      ..addOption('distance', help: 'Дистанція, км.', defaultsTo: '0')
      ..addOption('pulse', help: 'Середній пульс.', mandatory: true)
      ..addOption('wellbeing', help: 'Самопочуття, 1–5.', mandatory: true)
      ..addOption('device', help: 'ID трекера.', mandatory: true);
  }

  @override
  String get name => 'add';

  @override
  String get description => 'Додати тренування.';

  @override
  Future<int> run() async {
    // Опції мають той самий формат, що й поля CSV, тому розбирає їх той
    // самий конструктор.
    final activity = ActivityType.fromName(_required('activity'));
    final workout = Workout.fromCsv(
      [
        _required('date'),
        activity?.label ?? '',
        _required('duration'),
        options.option('distance') ?? '',
        _required('pulse'),
        _required('wellbeing'),
        _required('device'),
      ].join(fieldSeparator),
    );
    final issues = validateWorkout(workout);
    if (issues.isNotEmpty) throw FormatException(issues.join('; '));

    if (!await openStore().insert(workout)) {
      throw FormatException('тренування ${workout.id} вже є в щоденнику');
    }
    out.writeln('Додано: ${formatWorkout(workout)}');
    return 0;
  }

  /// Значення обов'язкової опції [name].
  String _required(String name) {
    // Звертання до пропущеної обов'язкової опції кидає ArgumentError, тому
    // її наявність перевіряється заздалегідь.
    if (!options.wasParsed(name)) usageException('Не вказано опцію --$name.');
    return options.option(name) ?? '';
  }
}

/// Команда `import`: завантажити тренування з файлу CSV.
class ImportCommand extends DiaryCommand {
  /// Створює команду імпорту; пропущені рядки описуються в [err].
  ImportCommand(super.out, this.err);

  /// Потік для повідомлень про пропущені рядки.
  final StringSink err;

  @override
  String get name => 'import';

  @override
  String get description => 'Імпортувати тренування з файлу CSV.';

  @override
  String get invocation => 'training_diary import <файл.csv>';

  @override
  Future<int> run() async {
    if (options.rest.length != 1) {
      usageException('Вкажіть рівно один файл CSV.');
    }

    final imported = <String, Workout>{};
    var skipped = 0;
    await for (final (:line, :result) in readWorkoutFile(options.rest.single)) {
      final workout = result.value;
      final issues = workout == null
          ? [result.error ?? 'невідома помилка']
          : validateWorkout(workout);
      if (workout == null || issues.isNotEmpty) {
        skipped++;
        err.writeln('Пропущено рядок $line: ${issues.join('; ')}');
      } else {
        imported[workout.id] = workout;
      }
    }

    await openStore().saveAll(imported.values);
    out.writeln('Імпортовано: ${imported.length}, пропущено рядків: $skipped');
    return 0;
  }
}

/// Команда `weather`: погода в дні останніх тренувань.
class WeatherCommand extends DiaryCommand {
  /// Створює команду погоди; клієнт для запитів створює [createClient].
  WeatherCommand(super.out, this.createClient) {
    argParser.addOption(
      'last',
      abbr: 'n',
      help: 'Для скількох останніх тренувань показати погоду.',
      defaultsTo: '3',
    );
  }

  /// Створює HTTP-клієнт.
  final http.Client Function() createClient;

  @override
  String get name => 'weather';

  @override
  String get description => 'Показати погоду в дні останніх тренувань.';

  @override
  Future<int> run() async {
    final count = positiveInt('last');
    final workouts = await openStore().loadAll();
    final latest = sortWorkouts(
      workouts,
      by: compareByDate,
      ascending: false,
    ).take(count);

    // Один клієнт на всі запити до того самого хосту.
    final client = createClient();
    try {
      final weatherClient = WeatherClient(client);
      for (final workout in latest) {
        final weather = await weatherClient.fetchDaily(workout.date);
        out.writeln('${workout.title}: $weather');
      }
    } finally {
      client.close();
    }
    return 0;
  }
}
