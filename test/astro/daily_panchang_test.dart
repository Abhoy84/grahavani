import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/daily_panchang.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';

/// The expected values were cross-checked against Swiss Ephemeris (limb end
/// times within 3 seconds, sunrise within 6) and the classical weekday tables.
void main() {
  late Ephemeris eph;
  const ist = Duration(hours: 5, minutes: 30);

  setUpAll(() {
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
  });

  DailyPanchang day(int y, int m, int d, {double lat = 28.6139, double lon = 77.2090, Duration off = ist}) =>
      DailyPanchang.compute(
          ephemeris: eph, year: y, month: m, day: d, latitude: lat, longitudeEast: lon, utcOffset: off);

  test('Holi 2024 (25 March, Delhi): Phalguna Purnima on a Monday', () {
    final p = day(2024, 3, 25);
    expect(p.varaName, 'Monday');
    expect(p.tithis.first.index, 14); // Purnima
    expect(DailyPanchang.tithiName(p.tithis.first.index), 'Purnima');
    expect(p.amantaMonthName, 'Phalguna');
    expect(p.adhikMasa, isFalse);
    // Purnima ends during the day, then Krishna Pratipada begins.
    expect(p.tithis.map((t) => t.index).toList(), [14, 15]);
  });

  test('limbs are contiguous from sunrise and cover the day', () {
    final p = day(2026, 11, 27, lat: 22.5726, lon: 88.3639);
    for (final spans in [p.tithis, p.nakshatras, p.yogas, p.karanas]) {
      expect(spans.first.start, p.sunrise);
      for (var i = 1; i < spans.length; i++) {
        expect(spans[i].start, spans[i - 1].end);
        expect(spans[i].index, isNot(spans[i - 1].index));
      }
      expect(spans.last.end.isAfter(p.nextSunrise!) || spans.last.end == p.nextSunrise, isTrue);
    }
    // Tithis last about a day, nakshatras about a day, karanas half a tithi.
    expect(p.tithis.length, inInclusiveRange(1, 3));
    expect(p.karanas.length, inInclusiveRange(2, 4));
  });

  test('Rahu Kaal is the classical eighth of the daytime for each weekday', () {
    // Monday 2024-03-25 is the 2nd eighth; Friday 2026-11-27 the 4th.
    for (final (y, m, d, part) in [(2024, 3, 25, 1), (2026, 11, 27, 3)]) {
      final p = day(y, m, d);
      final eighth = p.sunset!.difference(p.sunrise!) ~/ 8;
      expect(p.rahuKaal!.start.difference(p.sunrise!), eighth * part);
      expect(p.rahuKaal!.length, eighth);
    }
  });

  test('Choghadiya: 8 day and 8 night periods, contiguous, starting per weekday', () {
    final monday = day(2024, 3, 25);
    expect(monday.dayChoghadiya.length, 8);
    expect(monday.nightChoghadiya.length, 8);
    expect(monday.dayChoghadiya.first.kind, ChoghadiyaKind.amrit);
    expect(monday.nightChoghadiya.first.kind, ChoghadiyaKind.char);
    expect(monday.dayChoghadiya.first.start, monday.sunrise);
    expect(monday.dayChoghadiya.last.end, monday.sunset);
    expect(monday.nightChoghadiya.first.start, monday.sunset);
    expect(monday.nightChoghadiya.last.end, monday.nextSunrise);
    for (var i = 1; i < 8; i++) {
      expect(monday.dayChoghadiya[i].start, monday.dayChoghadiya[i - 1].end);
    }
    expect(ChoghadiyaKind.values.where((k) => k.good).map((k) => k.label),
        unorderedEquals(['Char', 'Labh', 'Amrit', 'Shubh']));
    final sunday = day(2024, 3, 24);
    expect(sunday.dayChoghadiya.first.kind, ChoghadiyaKind.udveg);
  });

  test('Abhijit muhurta is centred on solar noon; Brahma muhurta precedes sunrise', () {
    final p = day(2024, 3, 25);
    final noon = p.sunrise!.add(p.sunset!.difference(p.sunrise!) ~/ 2);
    final centre = p.abhijit!.start.add(p.abhijit!.length ~/ 2);
    expect(centre.difference(noon).abs(), lessThan(const Duration(seconds: 1)));
    expect(p.abhijit!.length.inMinutes, inInclusiveRange(44, 52));
    expect(p.brahmaMuhurta!.end.isBefore(p.sunrise!), isTrue);
    expect(p.sunrise!.difference(p.brahmaMuhurta!.start).inMinutes, inInclusiveRange(90, 100));
  });

  test('Amanta and Purnimanta month names differ by one during Krishna paksha', () {
    final krishna = day(2024, 3, 26); // day after Holi: Krishna paksha begins
    expect(krishna.paksha.name, 'krishna');
    expect(krishna.amantaMonthName, 'Phalguna');
    expect(krishna.purnimantaMonthName, 'Chaitra');
    final shukla = day(2024, 3, 20);
    expect(shukla.paksha.name, 'shukla');
    expect(shukla.purnimantaMonthName, shukla.amantaMonthName);
  });

  test('Sydney southern-hemisphere day works too', () {
    final p = day(2023, 1, 15, lat: -33.8688, lon: 151.2093, off: const Duration(hours: 11));
    expect(p.varaName, 'Sunday');
    expect(p.dayChoghadiya.first.kind, ChoghadiyaKind.udveg);
    expect(p.sunset!.isAfter(p.sunrise!), isTrue);
  });
}
