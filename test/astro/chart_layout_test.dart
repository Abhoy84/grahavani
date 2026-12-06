import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/chart_layout.dart';
import 'package:grahavani/astro/constants.dart';
import 'package:grahavani/astro/dignity.dart';
import 'package:grahavani/astro/divisional.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/kundli.dart';

void main() {
  late Kundli k;
  late Kundli noTime;

  setUpAll(() {
    final eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    final b = KundliBuilder(eph);
    k = b.build(birthUtc: DateTime.utc(1990, 5, 12, 9), latitude: 22.5726, longitudeEast: 88.3639);
    noTime = b.build(
        birthUtc: DateTime.utc(1990, 5, 12, 6, 30),
        latitude: 22.5726,
        longitudeEast: 88.3639,
        hasBirthTime: false);
  });

  Set<String> allLabels(ChartContents c) =>
      {for (final s in c.signs) for (final i in s) i.text.replaceAll('(R)', '')};

  test('rashi chart places every graha in its own sign plus the ascendant', () {
    final c = ChartBuilder.build(k, ChartKind.rashi)!;
    expect(c.ascendantSign, k.lagnaSign);
    expect(allLabels(c), {'Asc', ...Graha.values.map((g) => g.abbr)});
    for (final p in k.planets) {
      expect(c.signs[p.sign].any((i) => i.text.startsWith(p.graha.abbr)), isTrue,
          reason: p.graha.label);
    }
    // 9 grahas + Asc, no duplicates
    expect(c.signs.fold<int>(0, (n, s) => n + s.length), 10);
  });

  test('house 1 is the ascendant sign and houses follow in zodiac order', () {
    final c = ChartBuilder.build(k, ChartKind.rashi)!;
    expect(c.signOfHouse(1), k.lagnaSign);
    expect(c.signOfHouse(2), (k.lagnaSign! + 1) % 12);
    expect(c.signOfHouse(12), (k.lagnaSign! + 11) % 12);
    // The planet table's whole-sign house matches the chart's house.
    for (final p in k.planets) {
      expect(c.itemsInHouse(p.house!).any((i) => i.text.startsWith(p.graha.abbr)), isTrue);
    }
  });

  test('retrograde planets are marked, nodes are not', () {
    final c = ChartBuilder.build(k, ChartKind.rashi)!;
    final texts = [for (final s in c.signs) for (final i in s) i.text];
    expect(texts, contains('Me(R)')); // Mercury was retrograde on 12 May 1990
    expect(texts, contains('Ra'));
    expect(texts, isNot(contains('Ra(R)')));
  });

  test('navamsa chart uses navamsa signs and the navamsa lagna', () {
    final c = ChartBuilder.build(k, ChartKind.navamsa)!;
    expect(c.ascendantSign, k.lagnaNavamsaSign);
    for (final p in k.planets) {
      expect(c.signs[p.navamsaSign].any((i) => i.text.startsWith(p.graha.abbr)), isTrue);
    }
  });

  test('moon chart starts from the Moon sign and has no ascendant label', () {
    final c = ChartBuilder.build(k, ChartKind.moon)!;
    expect(c.ascendantSign, k.moon.sign);
    expect(allLabels(c).contains('Asc'), isFalse);
  });

  test('without birth time only the moon chart is available', () {
    expect(ChartBuilder.available(noTime), [ChartKind.moon]);
    expect(ChartBuilder.build(noTime, ChartKind.rashi), isNull);
    expect(ChartBuilder.build(noTime, ChartKind.navamsa), isNull);
    expect(ChartBuilder.build(noTime, ChartKind.moon), isNotNull);
    expect(ChartBuilder.available(k), ChartKind.values);
  });
  test('every divisional chart, D1 to D60, places the Lagna and all nine grahas', () {
    final vargas = [for (final kind in ChartKind.values) ?kind.varga];
    expect(vargas, Varga.values, reason: 'all 16, in order');
    for (final kind in ChartKind.values) {
      final v = kind.varga;
      if (v == null) continue; // the Moon chart has no Lagna
      final c = ChartBuilder.build(k, kind)!;
      expect(allLabels(c), {'Asc', ...Graha.values.map((g) => g.abbr)}, reason: kind.label);
      expect(c.signs.fold<int>(0, (n, s) => n + s.length), 10, reason: kind.label);
      expect(c.ascendantSign, v.signOf(k.lagnaLongitude!), reason: kind.label);
      for (final p in k.planets) {
        final sign = v.signOf(p.longitude);
        final item = c.signs[sign].singleWhere((i) => i.graha == p.graha);
        expect(item.degree, closeTo(v.degreeOf(p.longitude), 1e-9));
        // Exalted and debilitated follow the sign in this chart.
        expect(item.marks.contains(PlanetMark.exalted), DignityTable.of(p.graha, sign) == Dignity.exalted);
        expect(item.marks.contains(PlanetMark.debilitated), DignityTable.of(p.graha, sign) == Dignity.debilitated);
      }
    }
  });

  test('chart names', () {
    expect(ChartKind.rashi.label, 'Lagna (D1)');
    expect(ChartKind.moon.label, 'Moon chart');
    expect(ChartKind.moon.short, 'Moon');
    expect(ChartKind.dasamsa.label, 'Dasamsa (D10)');
    expect(ChartKind.shashtiamsa.short, 'D60');
    expect(ChartKind.dasamsa.description, 'Career and status');
  });
}
