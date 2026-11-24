import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/avakhada.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/kundli.dart';
import 'package:grahavani/astro/panchang.dart';
import 'package:grahavani/astro/sun_times.dart';
import 'package:grahavani/astro/time/julian.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/models/birth_profile.dart';

void main() {
  late Ephemeris eph;
  late List<Map<String, dynamic>> charts;

  setUpAll(() {
    TimezoneService.ensureInitialized();
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    charts = ((jsonDecode(File('test/fixtures/reference.json').readAsStringSync())
            as Map<String, dynamic>)['charts'] as List)
        .cast<Map<String, dynamic>>();
  });

  test('panchang and sunrise/sunset match the reference for 12 births', () {
    var worstRise = 0.0, worstSet = 0.0;
    for (final c in charts) {
      final name = c['name'] as String;
      final local = DateTime.parse('${c['local'].toString().replaceFirst(' ', 'T')}:00Z');
      final r = TimezoneService.resolve(
        local: CivilDateTime(local.year, local.month, local.day, local.hour, local.minute),
        timezoneId: c['tz'] as String,
      );
      final lat = (c['lat'] as num).toDouble(), lon = (c['lon'] as num).toDouble();
      final k = KundliBuilder(eph)
          .build(birthUtc: r.utc, latitude: lat, longitudeEast: lon);
      final p = Panchang.forKundli(
          kundli: k, ephemeris: eph, latitude: lat, longitudeEast: lon, utcOffset: r.offset);

      final ref = c['panchang'] as Map<String, dynamic>;
      expect(p.tithiNumber, ref['tithi'], reason: '$name tithi');
      expect(p.karanaIndex, ref['karanaIndex'], reason: '$name karana');
      expect(p.yogaIndex, ref['yoga'], reason: '$name yoga');
      expect(p.varaIndex, ref['vara'], reason: '$name vara');

      final sun = c['sun'] as Map<String, dynamic>;
      final riseSec = (Julian.fromUtc(p.sunTimes.sunrise!) - (sun['sunrise'] as num)) * 86400;
      expect(riseSec.abs(), lessThan(45), reason: '$name sunrise');
      worstRise = riseSec.abs() > worstRise ? riseSec.abs() : worstRise;
      // Reykjavik's June sunset falls after local midnight, a different civil
      // day than the reference search; compare sunsets elsewhere.
      if (lat.abs() < 60) {
        final setSec = (Julian.fromUtc(p.sunTimes.sunset!) - (sun['sunset'] as num)) * 86400;
        expect(setSec.abs(), lessThan(45), reason: '$name sunset');
        worstSet = setSec.abs() > worstSet ? setSec.abs() : worstSet;
      }
    }
    // ignore: avoid_print
    print('max sunrise error ${worstRise.toStringAsFixed(1)} s, sunset ${worstSet.toStringAsFixed(1)} s');
  });

  test('Delhi 15 Aug 1947 00:00 is Thursday (before sunrise), not Friday', () {
    final c = charts.firstWhere((c) => (c['name'] as String).startsWith('Delhi'));
    expect((c['panchang'] as Map)['vara'], 4);
  });

  test('tithi, karana and naming rules', () {
    String tithi(int n) => Panchang(
            tithiNumber: n, karanaIndex: 0, yogaIndex: 0, varaIndex: 0,
            nakshatra: 0, pada: 1, sunTimes: const SunTimes()).tithiName;
    expect(tithi(1), 'Pratipada');
    expect(tithi(15), 'Purnima');
    expect(tithi(16), 'Pratipada');
    expect(tithi(30), 'Amavasya');
    expect(Panchang.karanaNameAt(0), 'Kimstughna');
    expect(Panchang.karanaNameAt(1), 'Bava');
    expect(Panchang.karanaNameAt(7), 'Vishti');
    expect(Panchang.karanaNameAt(8), 'Bava');
    expect(Panchang.karanaNameAt(56), 'Vishti');
    expect([57, 58, 59].map(Panchang.karanaNameAt), ['Shakuni', 'Chatushpada', 'Naga']);
  });

  test('avakhada for Moon in Scorpio, Jyeshtha', () {
    final a = Avakhada.of(moonSign: 7, moonDegreeInSign: 25.6, nakshatra: 17);
    expect(a.varna, 'Brahmin');
    expect(a.vashya, 'Keeta');
    expect(a.yoni, 'Deer');
    expect(a.gana, 'Rakshasa');
    expect(a.nadi, 'Adi');
    expect(a.tatva, 'Water');
  });

  test('avakhada tables are complete and consistent', () {
    final ganas = <String, int>{};
    final nadis = <String, int>{};
    for (var n = 0; n < 27; n++) {
      final a = Avakhada.of(moonSign: 0, moonDegreeInSign: 1, nakshatra: n);
      ganas[a.gana] = (ganas[a.gana] ?? 0) + 1;
      nadis[a.nadi] = (nadis[a.nadi] ?? 0) + 1;
    }
    expect(ganas, {'Deva': 9, 'Manushya': 9, 'Rakshasa': 9});
    expect(nadis, {'Adi': 9, 'Madhya': 9, 'Antya': 9});
    expect(Avakhada.of(moonSign: 8, moonDegreeInSign: 5, nakshatra: 0).vashya, 'Manav');
    expect(Avakhada.of(moonSign: 8, moonDegreeInSign: 20, nakshatra: 0).vashya, 'Chatushpada');
    expect(Avakhada.of(moonSign: 9, moonDegreeInSign: 20, nakshatra: 0).vashya, 'Jalchar');
  });
}
