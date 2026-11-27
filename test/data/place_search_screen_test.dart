import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/data/geo/city_repository.dart';
import 'package:grahavani/data/geo/current_location.dart';
import 'package:grahavani/data/geo/online_place_search.dart';
import 'package:grahavani/data/models/birth_profile.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/features/profile_form/place_search_screen.dart';

class FakeOnline implements OnlinePlaceSearch {
  FakeOnline({this.results = const [], this.error});

  final List<OnlinePlace> results;
  final OnlineSearchException? error;
  final queries = <String>[];

  @override
  Future<List<OnlinePlace>> search(String query) async {
    queries.add(query);
    if (error != null) throw error!;
    return results;
  }
}

/// Answers only when the test says so.
class SlowOnline implements OnlinePlaceSearch {
  final pending = <String, Completer<List<OnlinePlace>>>{};

  @override
  Future<List<OnlinePlace>> search(String query) =>
      (pending[query] = Completer<List<OnlinePlace>>()).future;
}

class FakeLocation implements CurrentLocationService {
  FakeLocation({this.position, this.problem});

  final ({double latitude, double longitude})? position;
  final LocationProblem? problem;
  int calls = 0, settingsOpened = 0;

  @override
  Future<({double latitude, double longitude})> locate() async {
    calls++;
    if (problem != null) throw LocationException(problem!);
    return position!;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

const digha = OnlinePlace(
  name: 'Digha',
  latitude: 21.6225,
  longitude: 87.5069,
  district: 'Ramnagar-I',
  state: 'West Bengal',
  country: 'India',
  kind: 'town',
);

/// A village that is not in the offline list.
const junput = OnlinePlace(
  name: 'Junput',
  latitude: 21.7236,
  longitude: 87.8392,
  district: 'Contai-I',
  state: 'West Bengal',
  country: 'India',
  kind: 'village',
);

void main() {
  late CityRepository repo;

  setUpAll(() {
    repo = CityRepository(CityRepository.parseTsv(File(CityRepository.assetPath).readAsStringSync()));
  });

  /// Opens the search screen from a host page and returns what it pops.
  Future<BirthPlace? Function()> open(
    WidgetTester tester, {
    required OnlinePlaceSearch online,
    required CurrentLocationService location,
  }) async {
    BirthPlace? picked;
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        cityRepositoryProvider.overrideWith((ref) async => repo),
        onlinePlaceSearchProvider.overrideWithValue(online),
        currentLocationProvider.overrideWithValue(location),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => picked = await PlaceSearchScreen.open(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => picked;
  }

  /// Types and waits past the online pause, so the online answer is in.
  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(const Duration(milliseconds: 200)); // offline debounce
    await tester.pump(const Duration(milliseconds: 700)); // online pause
    await tester.pumpAndSettle();
  }

  testWidgets('with internet, a place missing offline appears by itself', (tester) async {
    final online = FakeOnline(results: [digha]);
    final picked = await open(tester, online: online, location: FakeLocation());
    await type(tester, 'Digha');

    expect(online.queries, ['Digha']);
    expect(find.text('Search more places online'), findsNothing, reason: 'no button any more');
    // Online result and the offline near-match (Madhya Pradesh) are both listed.
    expect(find.textContaining('Ramnagar-I, West Bengal, India'), findsOneWidget);
    expect(find.text('Dighāwāni'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, 'Digha'));
    await tester.pumpAndSettle();
    final p = picked()!;
    expect(p.name, 'Digha, Ramnagar-I, West Bengal, India');
    expect(p.latitude, 21.6225);
    expect(p.longitude, 87.5069);
    expect(p.timezoneId, 'Asia/Kolkata');
  });

  testWidgets('offline results show at once; online waits for a pause in typing', (tester) async {
    final online = FakeOnline(results: [digha]);
    await open(tester, online: online, location: FakeLocation());
    await tester.enterText(find.byType(TextField), 'Digha');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Dighāwāni'), findsOneWidget, reason: 'offline list needs no internet');
    expect(online.queries, isEmpty);
    expect(find.text('Looking for more places online...'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Dighal');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField), 'Digha');
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(online.queries, ['Digha'], reason: 'one request after typing stops');
  });

  testWidgets('short text is never sent online', (tester) async {
    final online = FakeOnline(results: [digha]);
    await open(tester, online: online, location: FakeLocation());
    await type(tester, 'Di');
    expect(online.queries, isEmpty);
    expect(find.text('Looking for more places online...'), findsNothing);
  });

  testWidgets('answers are remembered, so going back does not search again', (tester) async {
    final online = FakeOnline(results: [digha]);
    await open(tester, online: online, location: FakeLocation());
    await type(tester, 'Digha');
    await type(tester, 'Dighal');
    await type(tester, 'Digha');
    expect(online.queries, ['Digha', 'Dighal']);
    expect(find.textContaining('Ramnagar-I'), findsOneWidget);
  });

  testWidgets('a late answer for old text is ignored', (tester) async {
    final online = SlowOnline();
    await open(tester, online: online, location: FakeLocation());
    await tester.enterText(find.byType(TextField), 'Digha');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.enterText(find.byType(TextField), 'Junput');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 700));
    expect(online.pending.keys, ['Digha', 'Junput']);

    online.pending['Junput']!.complete([junput]);
    await tester.pump();
    online.pending['Digha']!.complete([digha]);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.textContaining('Contai-I'), findsOneWidget);
    expect(find.textContaining('Ramnagar-I'), findsNothing);
  });

  testWidgets('a place in both lists is shown once, from the offline list', (tester) async {
    final kolkata = repo.search('Kolkata').first;
    final online = FakeOnline(results: [
      OnlinePlace(
        name: 'Kolkata',
        latitude: kolkata.latitude + 0.01,
        longitude: kolkata.longitude,
        state: 'West Bengal',
        country: 'India',
        kind: 'city',
      ),
    ]);
    final picked = await open(tester, online: online, location: FakeLocation());
    await type(tester, 'Kolkata');
    expect(find.widgetWithText(ListTile, 'Kolkata'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'Kolkata'));
    await tester.pumpAndSettle();
    expect(picked()!.latitude, kolkata.latitude);
  });

  testWidgets('without internet the offline list is used, with a quiet note', (tester) async {
    await open(
      tester,
      online: FakeOnline(
        error: const OnlineSearchException('Could not reach the online search.', offline: true),
      ),
      location: FakeLocation(),
    );
    await type(tester, 'Digha');
    expect(find.text("You're offline: showing places saved on this phone."), findsOneWidget);
    expect(find.text('Dighāwāni'), findsOneWidget);
    expect(find.text('Could not reach the online search.'), findsNothing);
  });

  testWidgets('a busy service and empty results are explained', (tester) async {
    await open(
      tester,
      online: FakeOnline(error: const OnlineSearchException('not available right now')),
      location: FakeLocation(),
    );
    await type(tester, 'Digha');
    expect(find.textContaining('Online search is unavailable right now'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, online: FakeOnline(), location: FakeLocation());
    await type(tester, 'Xqzzy');
    expect(find.textContaining('No place found'), findsOneWidget);
    expect(find.text('Enter place manually'), findsOneWidget);
  });

  testWidgets('current location gives a place named after the nearest town', (tester) async {
    final loc = FakeLocation(position: (latitude: 21.6225, longitude: 87.5069));
    final picked = await open(tester, online: FakeOnline(), location: loc);
    expect(find.text('Use my current location'), findsOneWidget);
    expect(find.textContaining('stays on this phone'), findsOneWidget);

    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(loc.calls, 1);
    final p = picked()!;
    expect(p.name, startsWith('Near '));
    expect(p.name, contains('West Bengal'));
    expect(p.latitude, 21.6225);
    expect(p.timezoneId, 'Asia/Kolkata');
  });

  testWidgets('a blocked permission explains and offers Settings', (tester) async {
    final loc = FakeLocation(problem: LocationProblem.deniedForever);
    final picked = await open(tester, online: FakeOnline(), location: loc);
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('blocked for Grahavani'), findsOneWidget);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(loc.settingsOpened, 1);
    expect(picked(), isNull);
    expect(find.text('Use my current location'), findsOneWidget, reason: 'still on the search screen');
  });

  testWidgets('location turned off is explained without a Settings button', (tester) async {
    await open(tester, online: FakeOnline(), location: FakeLocation(problem: LocationProblem.serviceOff));
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Location is turned off'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('the current-location option shows only before typing', (tester) async {
    await open(tester, online: FakeOnline(), location: FakeLocation());
    await type(tester, 'Kolkata');
    expect(find.text('Use my current location'), findsNothing);
    expect(find.text('Kolkata'), findsWidgets);
  });
}
