/// Важке синхронне обчислення: моделювання пульсу за тривалий період.
library;

import 'dart:isolate';

/// Мінімальний пульс, який генерує модель, уд./хв.
const int _minSimulatedPulse = 60;

/// Діапазон пульсу, який генерує модель, уд./хв.
const int _pulseRange = 130;

/// Нижні межі пульсових зон 2–5, уд./хв (зона 1 — усе, що нижче).
const List<int> zoneThresholds = [114, 133, 152, 171];

/// Множник лінійного конгруентного генератора.
const int _lcgMultiplier = 1103515245;

/// Приріст лінійного конгруентного генератора.
const int _lcgIncrement = 12345;

/// Маска, що обмежує стан генератора 31 бітом.
const int _lcgMask = 0x7fffffff;

/// Розподіл змодельованих показань пульсу за зонами.
typedef ZoneStats = ({
  List<int> samplesInZone,
  double averageHeartRate,
  int samples,
});

/// Моделює [samples] посекундних показань пульсу й рахує, скільки з них
/// припадає на кожну з п'яти пульсових зон.
///
/// Обчислення суто синхронне й важке: десятки мільйонів ітерацій без
/// жодного очікування. Для відтворюваності використано власний
/// детермінований генератор із початковим станом [seed].
ZoneStats simulateHeartRateZones({required int samples, int seed = 7}) {
  final counts = List<int>.filled(zoneThresholds.length + 1, 0);
  var state = seed;
  var sum = 0;
  for (var i = 0; i < samples; i++) {
    state = (state * _lcgMultiplier + _lcgIncrement) & _lcgMask;
    final pulse = _minSimulatedPulse + state % _pulseRange;
    sum += pulse;
    var zone = 0;
    while (zone < zoneThresholds.length && pulse >= zoneThresholds[zone]) {
      zone++;
    }
    counts[zone]++;
  }
  return (
    samplesInZone: List.unmodifiable(counts),
    averageHeartRate: samples == 0 ? 0 : sum / samples,
    samples: samples,
  );
}

/// Виконує [simulateHeartRateZones] в окремому ізоляті.
///
/// Обчислення не стає швидшим, але головний ізолят під час нього не
/// блокується й може обробляти інші події.
Future<ZoneStats> simulateHeartRateZonesInIsolate({
  required int samples,
  int seed = 7,
}) => Isolate.run(() => simulateHeartRateZones(samples: samples, seed: seed));

/// Порівнює два розподіли [a] і [b] за значенням.
///
/// Записи порівнюються за полями, але поле-список порівнюється за
/// посиланням, тому списки зон звіряються поелементно.
bool sameZoneStats(ZoneStats a, ZoneStats b) =>
    a.samples == b.samples &&
    a.averageHeartRate == b.averageHeartRate &&
    a.samplesInZone.length == b.samplesInZone.length &&
    Iterable<int>.generate(a.samplesInZone.length)
        .every((i) => a.samplesInZone[i] == b.samplesInZone[i]);
