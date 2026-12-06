import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/app.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/data/chat_providers.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/services/ai_service.dart';
import 'package:grahavani/services/report_service.dart';
import 'package:hive_ce/hive_ce.dart';

import '../support/test_profile.dart';

class _Reports implements AiReportService {
  bool fail = false;
  final sent = <({String reply, String reason})>[];

  @override
  Future<void> sendReport({required String reply, required String reason}) async {
    if (fail) throw StateError('offline');
    sent.add((reply: reply, reason: reason));
  }
}

void main() {
  late LocalStore store;
  late Ephemeris eph;
  late _Reports reports;

  setUpAll(() {
    TimezoneService.ensureInitialized();
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
  });

  setUp(() async {
    store = await LocalStore.inMemory();
    await store.setSetting(SettingKeys.onboardingDone, true);
    await store.saveProfile(testProfile());
    // A saved conversation, so no network or AI is involved.
    await store.saveChat('p1', [
      ChatTurn(fromUser: true, text: 'How is my health?', at: DateTime.utc(2026, 11, 27, 5)).toJson(),
      ChatTurn(fromUser: false, text: 'Take care of your sleep.', at: DateTime.utc(2026, 11, 27, 5, 1)).toJson(),
    ]);
    reports = _Reports();
  });

  tearDown(Hive.close);

  Future<void> openChat(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          aiReportServiceProvider.overrideWithValue(reports),
          ephemerisProvider.overrideWith((ref) async => eph),
        ],
        child: const GrahavaniApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Vaani')));
    await tester.pumpAndSettle();
  }

  Future<void> chooseReason(WidgetTester tester, String reason) async {
    await tester.tap(find.text(reason));
    await tester.pumpAndSettle();
  }

  testWidgets('each AI answer is labelled and has a Report action', (tester) async {
    await openChat(tester);
    expect(find.text('Take care of your sleep.', findRichText: true), findsOneWidget);
    expect(find.text('AI-generated'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
    // The person's own question has no Report action.
    expect(find.text('How is my health?', findRichText: true), findsOneWidget);
  });

  testWidgets('reporting hides the answer, sends it and confirms', (tester) async {
    await openChat(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Report this answer'), findsOneWidget);
    for (final r in AiReportReasons.all) {
      expect(find.text(r), findsOneWidget);
    }

    await chooseReason(tester, 'Medical, legal or financial advice');

    expect(reports.sent.single.reply, 'Take care of your sleep.');
    expect(reports.sent.single.reason, 'Medical, legal or financial advice');
    expect(find.text('Take care of your sleep.', findRichText: true), findsNothing);
    expect(find.text('You reported this answer. It is hidden.'), findsOneWidget);
    expect(find.textContaining('has been reported'), findsOneWidget);
    expect(find.text('Report'), findsNothing);
  });

  testWidgets('when the report cannot be sent the answer is still hidden and the person is told', (tester) async {
    reports.fail = true;
    await openChat(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await chooseReason(tester, 'Something else');

    expect(find.text('You reported this answer. It is hidden.'), findsOneWidget);
    expect(find.textContaining('could not be sent'), findsOneWidget);
    expect(reports.sent, isEmpty);
  });

  testWidgets('closing the reason list without choosing changes nothing', (tester) async {
    await openChat(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5)); // tap outside the dialog
    await tester.pumpAndSettle();

    expect(find.text('Take care of your sleep.', findRichText: true), findsOneWidget);
    expect(reports.sent, isEmpty);
  });

  testWidgets('a question handed over from Home appears in the chat box, unsent', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          aiReportServiceProvider.overrideWithValue(reports),
          ephemerisProvider.overrideWith((ref) async => eph),
        ],
        child: const GrahavaniApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    container.read(chatDraftProvider.notifier).set('How does this week look for me?');

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Vaani')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'How does this week look for me?');
    expect(container.read(chatDraftProvider), isNull, reason: 'taken once');
    // Not sent: the saved conversation still has only its two messages.
    expect(store.loadChat('p1').length, 2);
  });
}
