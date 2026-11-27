import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/astro/forecast.dart';
import 'package:grahavani/astro/kundli.dart';
import 'package:grahavani/data/chat_providers.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/features/home/forecast_section.dart';

void main() {
  late ForecastSet set;
  const ist = Duration(hours: 5, minutes: 30);

  setUpAll(() {
    final eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
    final k = KundliBuilder(eph)
        .build(birthUtc: DateTime.utc(1990, 5, 12, 9), latitude: 22.5726, longitudeEast: 88.3639);
    // Saturday 28 Nov 2026, 10:00 in India.
    set = Forecaster(ephemeris: eph, natal: k, utcOffset: ist).all(DateTime.utc(2026, 11, 28, 4, 30));
  });

  Future<ProviderContainer> show(WidgetTester tester, {VoidCallback? onAsk}) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [forecastProvider.overrideWith((ref) async => set)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: ForecastSection(onAsk: onAsk))),
      ),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  String stars(int r) => '${'★' * r}${'☆' * (5 - r)}';

  testWidgets('opens on today with rating, star and reading', (tester) async {
    await show(tester);
    expect(find.text('Your Forecast'.toUpperCase()), findsOneWidget);
    expect(find.text('Saturday, 28 November'), findsOneWidget);
    expect(find.text(stars(set.day.rating)), findsOneWidget);
    expect(find.text(set.day.ratingLabel), findsOneWidget);
    expect(find.text(set.day.summary), findsOneWidget);
    expect(find.textContaining('${set.day.tara!.label} tara'), findsOneWidget); // inside the reading
    expect(find.textContaining('Guidance, not certainty'), findsOneWidget);
  });

  testWidgets('week shows the seven days Monday to Sunday', (tester) async {
    await show(tester);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Week of 23 - 29 Nov'), findsOneWidget);
    for (final d in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(find.text(d), findsOneWidget, reason: d);
    }
    expect(find.text('The planets'), findsOneWidget);
    expect(find.text(stars(set.week.rating)), findsOneWidget);
  });

  testWidgets('month and year show their planets and key dates', (tester) async {
    await show(tester);
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Key dates'), findsOneWidget);
    expect(find.textContaining('moon in'), findsWidgets); // new and full moon lines

    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);
    expect(find.textContaining('Jupiter in the'), findsWidgets);
    expect(find.textContaining('Saturn in the'), findsWidgets);
  });

  testWidgets('"Ask Jyotish Guru" hands a question about the chosen period to the chat', (tester) async {
    var asked = 0;
    final container = await show(tester, onAsk: () => asked++);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask Jyotish Guru about this'));
    await tester.pumpAndSettle();

    expect(asked, 1);
    expect(container.read(chatDraftProvider), 'How does this week (23 - 29 Nov) look for me, based on my chart and the transits?');

    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask Jyotish Guru about this'));
    await tester.pumpAndSettle();
    expect(container.read(chatDraftProvider), contains('main themes of 2026'));
  });
}
