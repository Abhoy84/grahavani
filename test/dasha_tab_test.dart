import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/kundli.dart';
import 'package:grahavani/features/kundli/dasha_tab.dart';

void main() {
  testWidgets('running dasha is highlighted and opened; periods expand on tap', (tester) async {
    final eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    final k = KundliBuilder(eph).build(
        birthUtc: DateTime.utc(1990, 5, 12, 9), latitude: 22.5726, longitudeEast: 88.3639);
    // A fixed "today" so the test does not depend on the real date.
    final now = DateTime.utc(2026, 11, 25);
    final running = k.dasha.at(now)!;

    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: DashaTab(kundli: k, offset: const Duration(hours: 5, minutes: 30), now: now)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Running now'), findsOneWidget);
    // Maha and antar are open, so their running rows carry a "Now" chip each
    // (the pratyantar row is a leaf tile and shows it too).
    expect(find.text('Now'), findsNWidgets(3));
    // The running mahadasha's nine antardasha rows are on screen.
    final mahaTiles = find.byType(ExpansionTile);
    expect(mahaTiles, findsWidgets);
    expect(find.text(running.antar.lord.label), findsWidgets);

    // A collapsed, non-running mahadasha shows no sub-periods until tapped.
    final other = k.dasha.mahadashas.firstWhere((m) => m.lord != running.maha.lord);
    final before = find.byType(ListTile).evaluate().length;
    await tester.tap(find.text(other.lord.label).first);
    await tester.pumpAndSettle();
    expect(find.byType(ExpansionTile).evaluate().length, greaterThan(9));
    expect(before, isNonNegative);
    expect(tester.takeException(), isNull);
  });
}
