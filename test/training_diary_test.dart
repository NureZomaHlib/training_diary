import 'package:test/test.dart';
import 'package:training_diary/training_diary.dart';

void main() {
  final today = DateTime(2026, 11, 15);

  Workout sample({
    DateTime? date,
    ActivityType activity = ActivityType.running,
    Duration duration = const Duration(minutes: 40),
    double distanceKm = 8,
    int heartRate = 150,
    int wellbeing = 4,
  }) => Workout(
    date: date ?? DateTime(2026, 11, 1),
    activity: activity,
    duration: duration,
    distanceKm: distanceKm,
    heartRate: heartRate,
    wellbeing: wellbeing,
    deviceId: 'GRM-4821-7731',
  );

  group('parseDate', () {
    test('розбирає коректну дату', () {
      expect(parseDate('2026-10-05'), DateTime(2026, 10, 5));
    });

    test('відкидає дати, які DateTime.tryParse нормалізує', () {
      expect(parseDate('2026-02-30'), isNull);
      expect(parseDate('2026-13-01'), isNull);
    });

    test('відкидає неправильний формат', () {
      expect(parseDate('2026-1-5'), isNull);
      expect(parseDate('вчора'), isNull);
    });
  });

  group('parseDuration', () {
    test('розбирає г:хх', () {
      expect(parseDuration('1:35'), const Duration(hours: 1, minutes: 35));
    });

    test('відкидає інші формати', () {
      expect(parseDuration('45хв'), isNull);
      expect(parseDuration('1:75'), isNull);
    });
  });

  group('parseLine', () {
    test('розбирає коректний рядок', () {
      final result = parseLine('2026-09-02;біг;0:42;7.1;152;4;GRM-4821-7731');
      expect(result.error, isNull);
      expect(result.value?.distanceKm, 7.1);
      expect(result.value?.duration, const Duration(minutes: 42));
    });

    test('повідомляє про відсутнє поле', () {
      final result = parseLine('2026-09-24;біг;0:38;6.5;149;GRM-4821-7731');
      expect(result.value, isNull);
      expect(result.error, contains('очікувалося 7 полів'));
    });

    test('повідомляє про нечислове значення', () {
      final result = parseLine(
        '2026-10-01;велосипед;1:15;двадцять;133;4;GRM-4821-7731',
      );
      expect(result.error, contains('дистанція'));
    });

    test('повідомляє про невідомий вид активності', () {
      final result = parseLine('2026-11-05;теніс;0:55;0;133;4;GRM-4821-7731');
      expect(result.error, contains('невідомий вид активності'));
    });

    test('повідомляє про невірний ідентифікатор трекера', () {
      final result = parseLine('2026-11-05;плавання;0:55;2.0;133;4;xmi-1');
      expect(result.error, contains('трекера'));
    });
  });

  group('Workout', () {
    const line = '2026-09-02;біг;0:42;7.1;152;4;GRM-4821-7731';

    test("fromCsv розбирає рядок у поля об'єкта", () {
      final workout = Workout.fromCsv(line);
      expect(workout.activity, ActivityType.running);
      expect(workout.date, DateTime(2026, 9, 2));
      expect(workout.paceSecondsPerKm, 355);
    });

    test('fromCsv кидає FormatException для пошкодженого рядка', () {
      expect(() => Workout.fromCsv('зламаний'), throwsFormatException);
    });

    test('cached повертає той самий екземпляр для того самого рядка', () {
      expect(identical(Workout.cached(line), Workout.cached(line)), isTrue);
      expect(identical(Workout.fromCsv(line), Workout.fromCsv(line)), isFalse);
    });

    test("рівні за значенням об'єкти дають один елемент у Set", () {
      final a = Workout.fromCsv(line);
      final b = Workout.fromCsv(line);
      expect(a, b);
      expect({a, b}, hasLength(1));
    });

    test('обчислювані властивості', () {
      expect(sample(heartRate: 170).isHighIntensity, isTrue);
      expect(sample().calories, closeTo(9.8 * 70 * 40 / 60, 0.001));
    });
  });

  test('parseAll нумерує рядки з помилками з одиниці', () {
    final (:workouts, :errors) = parseAll([
      '2026-09-02;біг;0:42;7.1;152;4;GRM-4821-7731',
      'зламаний рядок',
    ]);
    expect(workouts, hasLength(1));
    expect(errors.single, startsWith('рядок 2:'));
  });

  test('makeCounter створює незалежні лічильники', () {
    final a = makeCounter();
    final b = makeCounter();
    expect([a(), a(), b(), a()], [1, 2, 1, 3]);
  });

  group('validateWorkout', () {
    test('коректний запис не має порушень', () {
      expect(validateWorkout(sample(), today: today), isEmpty);
    });

    test('виявляє кілька порушень одночасно', () {
      final issues = validateWorkout(
        sample(heartRate: 250, wellbeing: 7, distanceKm: -1),
        today: today,
      );
      expect(issues, hasLength(3));
    });

    test('виявляє дату в майбутньому', () {
      final issues = validateWorkout(
        sample(date: DateTime(2027)),
        today: today,
      );
      expect(issues.single, contains('майбутньому'));
    });
  });

  group('аналітика', () {
    final items = [
      sample(distanceKm: 5, heartRate: 140),
      sample(activity: ActivityType.yoga, distanceKm: 0, heartRate: 90),
      sample(
        distanceKm: 10,
        heartRate: 170,
        duration: const Duration(hours: 1),
      ),
    ];

    test('згортання', () {
      expect(items.totalDistance, 15);
      expect(items.averageHeartRate, 400 / 3);
      expect(<Workout>[].averageHeartRate, isNull);
      expect(items.longest?.distanceKm, 10);
      expect(<Workout>[].longest, isNull);
    });

    test('firstHighIntensity', () {
      expect(firstHighIntensity(items)?.heartRate, 170);
      expect(firstHighIntensity(items.take(2)), isNull);
    });

    test('групування', () {
      final groups = groupByActivity(items);
      expect(
        groups.keys,
        unorderedEquals([ActivityType.running, ActivityType.yoga]),
      );
      expect(groups[ActivityType.running], hasLength(2));
    });

    test('сортування не змінює вихідний список і враховує напрям', () {
      final desc = sortWorkouts(items, by: compareByDistance, ascending: false);
      expect(desc.map((w) => w.distanceKm), [10, 5, 0]);
      expect(items.first.distanceKm, 5);
    });

    test('фабрики предикатів', () {
      expect(items.where(byActivity(ActivityType.yoga)), hasLength(1));
      expect(items.where(minDistance(5)), hasLength(2));
    });

    test('темп і вік запису', () {
      expect(items[0].paceSecondsPerKm, 480);
      expect(items[1].paceSecondsPerKm, isNull);
      expect(ageInDays(items[0], today), 14);
    });
  });

  test('maskDeviceIds приховує серійну частину', () {
    expect(
      maskDeviceIds('трекер GRM-4821-7731 і XMI-1034-5520'),
      'трекер GRM-****-7731 і XMI-****-5520',
    );
  });

  test('buildReport використовує параметри', () {
    final report = buildReport(
      [sample()],
      topCount: 1,
      separator: ' ; ',
      today: today,
    );
    expect(report, contains('Топ-1'));
    expect(report, contains(' ; '));
    expect(report, isNot(contains('4821')));
  });
}
