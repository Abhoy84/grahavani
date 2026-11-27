import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/forecast.dart';
import 'package:grahavani/astro/kundli.dart';
import 'package:grahavani/astro/transits.dart';

import '../support/synthetic_kundli.dart';

void main() {
  late Ephemeris eph;
  late Kundli kolkata; // 12 May 1990, Moon in Scorpio (Jyeshtha)
  const ist = Duration(hours: 5, minutes: 30);

  setUpAll(() {
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    kolkata = KundliBuilder(eph)
        .build(birthUtc: DateTime.utc(1990, 5, 12, 9), latitude: 22.5726, longitudeEast: 88.3639);
  });

  Forecaster f([Kundli? k]) => Forecaster(ephemeris: eph, natal: k ?? kolkata, utcOffset: ist);

  group('classical rules', () {
    test('Gochar: favourable houses from the Moon (Phaladeepika)', () {
      expect(Gochar.favourableHouses[Graha.sun], {3, 6, 10, 11});
      expect(Gochar.favourableHouses[Graha.moon], {1, 3, 6, 7, 10, 11});
      expect(Gochar.favourableHouses[Graha.mars], {3, 6, 11});
      expect(Gochar.favourableHouses[Graha.mercury], {2, 4, 6, 8, 10, 11});
      expect(Gochar.favourableHouses[Graha.jupiter], {2, 5, 7, 9, 11});
      expect(Gochar.favourableHouses[Graha.venus], {1, 2, 3, 4, 5, 8, 9, 11, 12});
      expect(Gochar.favourableHouses[Graha.saturn], {3, 6, 11});
      expect(Gochar.favourableHouses[Graha.rahu], {3, 6, 11});
      expect(Gochar.favourableHouses.keys.toSet(), Graha.values.toSet());
    });

    test('houses are counted from the Moon sign, the Moon sign itself being the 1st', () {
      expect(Gochar.houseFrom(7, 7), 1);
      expect(Gochar.houseFrom(7, 8), 2);
      expect(Gochar.houseFrom(7, 6), 12);
      expect(Gochar.houseFrom(11, 0), 2);
    });

    test('taras run in a cycle of nine from the birth nakshatra', () {
      expect(Tara.of(birthNakshatra: 5, dayNakshatra: 5), Tara.janma);
      expect(Tara.of(birthNakshatra: 5, dayNakshatra: 6), Tara.sampat);
      expect(Tara.of(birthNakshatra: 5, dayNakshatra: 7), Tara.vipat);
      expect(Tara.of(birthNakshatra: 5, dayNakshatra: 13), Tara.paramaMitra);
      expect(Tara.of(birthNakshatra: 5, dayNakshatra: 14), Tara.janma); // 10th star repeats
      expect(Tara.of(birthNakshatra: 25, dayNakshatra: 0), Tara.vipat); // wraps past Revati
      expect([for (final t in Tara.values) t.score], [0, 1, -1, 1, -1, 1, -1, 1, 1]);
    });
  });

  group('today', () {
    test('a day forecast is consistent with where the Moon really is', () {
      final date = DateTime.utc(2026, 11, 28);
      final d = f().day(date);
      final noon = DateTime.utc(2026, 11, 28, 12).subtract(ist);
      final moonSign = Transits.signAt(eph, Graha.moon, noon);
      final house = Gochar.houseFrom(kolkata.moon.sign, moonSign);
      expect(d.period, ForecastPeriod.day);
      expect(d.firstDay, date);
      expect(d.influences.single.graha, Graha.moon);
      expect(d.influences.single.house, house);
      expect(d.chandrashtama, house == 8);
      expect(d.rating, inInclusiveRange(1, 5));
      expect(d.tara, isNotNull);
      expect(d.summary, isNotEmpty);
      expect(d.dashaNote, startsWith('Running dasha:'));
    });

    test('Chandrashtama (Moon in the 8th from the birth Moon) is never rated above 2', () {
      // Find a day in Dec 2026 when the Moon is in the 8th from a Scorpio Moon, i.e. in Gemini.
      for (var day = 1; day <= 31; day++) {
        final d = f().day(DateTime.utc(2026, 12, day));
        if (d.chandrashtama) {
          expect(d.rating, lessThanOrEqualTo(2));
          expect(d.summary, contains('Chandrashtama'));
          expect(d.influences.single.house, 8);
          return;
        }
      }
      fail('no Chandrashtama day found in a month (the Moon passes every sign each month)');
    });

    test('the Moon changing sign during the day is listed with its time', () {
      // The Moon changes sign roughly every 2.3 days; find such a day.
      for (var day = 1; day <= 5; day++) {
        final d = f().day(DateTime.utc(2026, 12, day));
        final moves = d.events.where((e) => e.text.startsWith('Moon '));
        if (moves.isNotEmpty) {
          final local = moves.first.at.add(ist);
          expect(local.day, day);
          return;
        }
      }
      fail('the Moon did not change sign in five days');
    });
  });

  group('this week', () {
    test('Monday to Sunday, seven rated days, today inside', () {
      final w = f().week(DateTime.utc(2026, 11, 28)); // a Saturday
      expect(w.firstDay, DateTime.utc(2026, 11, 23));
      expect(w.lastDay, DateTime.utc(2026, 11, 29));
      expect(w.days.length, 7);
      expect(w.days.first.date.weekday, DateTime.monday);
      for (final d in w.days) {
        expect(d.rating, inInclusiveRange(1, 5));
      }
      final avg = w.days.map((d) => d.rating).reduce((a, b) => a + b) / 7;
      expect(w.rating, avg.round());
      expect(w.influences.map((i) => i.graha), [Graha.sun, Graha.mars, Graha.mercury, Graha.venus]);
    });

    test('best and gentle days in the summary match the day ratings', () {
      final w = f().week(DateTime.utc(2026, 12, 9));
      for (final d in w.days.where((d) => d.chandrashtama)) {
        expect(w.summary, contains(ForecastTexts.weekday(d.date)));
      }
      if (w.days.any((d) => d.rating >= 4)) expect(w.summary, contains('Best days:'));
    });
  });

  group('this month', () {
    test('calendar month with dated events inside it, in order', () {
      final m = f().month(DateTime.utc(2026, 12, 9));
      expect(m.firstDay, DateTime.utc(2026, 12, 1));
      expect(m.lastDay, DateTime.utc(2026, 12, 31));
      final from = DateTime.utc(2026, 12, 1).subtract(ist);
      final to = DateTime.utc(2027, 1, 1).subtract(ist);
      for (var i = 0; i < m.events.length; i++) {
        expect(m.events[i].at.isBefore(from), isFalse);
        expect(m.events[i].at.isBefore(to), isTrue);
        if (i > 0) expect(m.events[i].at.isBefore(m.events[i - 1].at), isFalse);
      }
      // Every month has a new moon and a full moon (or nearly: at least one of each in December 2026).
      expect(m.events.where((e) => e.text.startsWith('New moon')), isNotEmpty);
      expect(m.events.where((e) => e.text.startsWith('Full moon')), isNotEmpty);
      // The Sun changes sign once a month (Dhanu Sankranti mid-December).
      expect(m.events.where((e) => e.text.startsWith('Sun enters')).length, 1);
    });
  });

  group('this year', () {
    test('2027: Saturn enters Aries in June and steps back into Pisces later', () {
      final y = f().year(DateTime.utc(2027, 3, 1));
      expect(y.firstDay, DateTime.utc(2027, 1, 1));
      expect(y.lastDay, DateTime.utc(2027, 12, 31));
      final saturn = y.events.where((e) => e.text.startsWith('Saturn')).toList();
      expect(saturn.length, 2);
      expect(saturn[0].text, startsWith('Saturn enters Aries'));
      expect(saturn[0].at.month, 6);
      expect(saturn[1].text, startsWith('Saturn moves back into Pisces'));
      expect(y.influences.map((i) => i.graha), [Graha.jupiter, Graha.saturn, Graha.rahu, Graha.ketu]);
      // Rahu and Ketu are always opposite.
      expect((y.influences[2].sign - y.influences[3].sign + 12) % 12, 6);
    });

    test('Sade Sati starting or ending in the year is listed', () {
      // Capricorn Moon: Sade Sati ends on 29 March 2025.
      final k = syntheticKundli(longitudes: {Graha.moon: at(9)});
      final y = f(k).year(DateTime.utc(2025, 6, 1));
      final end = y.events.where((e) => e.text == 'Sade Sati ends').single;
      expect(end.at.month, 3);
      expect(end.favourable, isTrue);
      // Aquarius Moon: Sade Sati begins in January 2020.
      final k2 = syntheticKundli(longitudes: {Graha.moon: at(10)});
      final y2 = f(k2).year(DateTime.utc(2020, 6, 1));
      expect(y2.events.where((e) => e.text == 'Sade Sati begins').single.at.month, 1);
    });

    test('dasha changes in the year are listed', () {
      // Over ten years at least one antardasha must begin.
      var found = false;
      for (var year = 2026; year < 2036 && !found; year++) {
        found = f().year(DateTime.utc(year, 6, 1)).events.any((e) => e.text.endsWith('antardasha begins'));
      }
      expect(found, isTrue);
    });
  });

  group('all four together', () {
    test('uses the local date of now and keeps ratings in range', () {
      // 23:30 UTC on 27 Nov is already 28 Nov in India.
      final s = f().all(DateTime.utc(2026, 11, 27, 23, 30));
      expect(s.day.firstDay, DateTime.utc(2026, 11, 28));
      expect(s.of(ForecastPeriod.week), same(s.week));
      for (final p in ForecastPeriod.values) {
        expect(s.of(p).rating, inInclusiveRange(1, 5));
        expect(s.of(p).ratingLabel, isNotEmpty);
      }
    });

    test('works without a birth time (Moon-based only)', () {
      final k = KundliBuilder(eph).build(
          birthUtc: DateTime.utc(1990, 5, 12, 6, 30), latitude: 22.57, longitudeEast: 88.36, hasBirthTime: false);
      final s = f(k).all(DateTime.utc(2026, 11, 28, 6));
      expect(s.year.influences, isNotEmpty);
    });

    test('calm wording across a whole year of daily, weekly and monthly readings', () {
      const bad = ['doom', 'curse', 'danger', 'death', 'disaster', 'ruin', 'unlucky', 'bad luck'];
      final texts = <String>[];
      for (var m = 1; m <= 12; m++) {
        final date = DateTime.utc(2027, m, 10);
        final s = f().all(date.subtract(ist).add(const Duration(hours: 12)));
        for (final p in ForecastPeriod.values) {
          final x = s.of(p);
          texts
            ..add(x.summary)
            ..addAll(x.influences.map((i) => i.text))
            ..addAll(x.events.map((e) => e.text));
        }
      }
      for (final t in [...Tara.values.map((t) => t.meaning), ...texts]) {
        for (final word in bad) {
          expect(t.toLowerCase().contains(word), isFalse, reason: '"$word" in: $t');
        }
      }
    });
  });

  test('a topic with mixed influences is in neither Favours nor Take care', () {
    const mixed = Influence(graha: Graha.venus, sign: 6, house: 12, favourable: true);
    const care = Influence(graha: Graha.mercury, sign: 6, house: 12, favourable: false);
    const career = Influence(graha: Graha.mars, sign: 3, house: 10, favourable: false);
    final p = PeriodForecast(
      period: ForecastPeriod.week,
      firstDay: DateTime.utc(2026, 11, 23),
      lastDay: DateTime.utc(2026, 11, 29),
      rating: 3,
      summary: '',
      influences: const [mixed, care, career],
      events: const [],
      dashaNote: '',
    );
    expect(p.favours, isEmpty);
    expect(p.takeCare, ['career and reputation']);
  });

  test('Rahu "enters" a sign (its normal backward motion), planets "move back" when retrograde', () {
    final y = f().year(DateTime.utc(2026, 6, 1));
    final rahu = y.events.where((e) => e.text.startsWith('Rahu')).single;
    expect(rahu.text, startsWith('Rahu enters Capricorn'));
    final y27 = f().year(DateTime.utc(2027, 6, 1));
    expect(y27.events.any((e) => e.text.startsWith('Saturn moves back into Pisces')), isTrue);
  });
}
