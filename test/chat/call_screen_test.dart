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
import 'package:grahavani/features/call/call_controller.dart';
import 'package:grahavani/features/call/vaani_portrait.dart';
import 'package:grahavani/services/call/live_link.dart';
import 'package:hive_ce/hive_ce.dart';

import '../support/test_profile.dart';
import 'call_controller_test.dart' show FakeConnector, FakeEars, FakeLink, FakeMic, FakeSpeaker, FakeVoice, tone;
import 'chat_notifier_test.dart' show FakeBackend, FakeReports;

void main() {
  late LocalStore store;
  late Ephemeris eph;

  setUpAll(() {
    TimezoneService.ensureInitialized();
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
  });

  setUp(() async {
    store = await LocalStore.inMemory();
    await store.setSetting(SettingKeys.onboardingDone, true);
    await store.saveProfile(testProfile());
  });

  tearDown(Hive.close);

  Future<void> openCall(
    WidgetTester tester, {
    required FakeEars ears,
    required FakeVoice voice,
    required FakeBackend backend,
    LiveConnector? live,
    FakeSpeaker? speaker,
  }) async {
    // A still Vaani, so the screen can settle.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          aiReportServiceProvider.overrideWithValue(FakeReports()),
          ephemerisProvider.overrideWith((ref) async => eph),
          astrologerBackendProvider.overrideWithValue(backend),
          callEarsProvider.overrideWith((ref) => ears),
          callVoiceProvider.overrideWith((ref) => voice),
          callMicProvider.overrideWith((ref) => FakeMic()),
          callSpeakerProvider.overrideWith((ref) => speaker ?? FakeSpeaker()),
          liveConnectorProvider.overrideWithValue(live),
        ],
        child: const GrahavaniApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Vaani')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Call Vaani'));
    await tester.pumpAndSettle();
  }

  testWidgets('call Vaani from the chat, ask by voice, hear the answer, end the call', (tester) async {
    final ears = FakeEars();
    final voice = FakeVoice();
    final backend = FakeBackend((_) => Stream.value('Jupiter favours marriage in 2027. Stay patient.'));
    await openCall(tester, ears: ears, voice: voice, backend: backend);

    // Looks like a call and says it is an AI.
    expect(find.text('Voice call'), findsOneWidget);
    expect(find.text('AI'), findsOneWidget);
    expect(find.textContaining('not a real person'), findsOneWidget);
    expect(voice.spoken.single.text, CallLanguage.english.greeting);
    expect(find.text('Listening...'), findsOneWidget);

    ears.say('When will I marry?');
    await tester.pumpAndSettle();
    expect(backend.spoken, [true]);
    expect(voice.spoken.skip(1).map((s) => s.text), ['Jupiter favours marriage in 2027.', 'Stay patient.']);
    expect(find.text('Listening...'), findsOneWidget);

    // Microphone off: Vaani waits.
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('Microphone off'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.call_end_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Voice call'), findsNothing, reason: 'back in the chat');
    // The voice question and answer are in the chat.
    expect(find.text('When will I marry?', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Call Vaani'), findsOneWidget);
  });

  testWidgets('first call: choose the natural voice, Vaani hears any language, then falls back', (tester) async {
    final ears = FakeEars();
    final voice = FakeVoice();
    final first = FakeLink();
    final second = FakeLink();
    final connector = FakeConnector([first, second]);
    final speaker = FakeSpeaker();
    await openCall(
      tester,
      ears: ears,
      voice: voice,
      backend: FakeBackend((_) => Stream.value('typed')),
      live: connector,
      speaker: speaker,
    );

    // The choice explains what each voice sends.
    expect(find.text('Choose how Vaani talks'), findsOneWidget);
    expect(find.textContaining('Your voice goes to'), findsOneWidget);
    expect(find.byIcon(Icons.call_end_rounded), findsNothing, reason: 'controls wait for the choice');

    await tester.tap(find.text('Natural voice'));
    await tester.pumpAndSettle();
    expect(find.text('Voice call  ·  natural voice'), findsOneWidget);
    expect(find.text('Listening...  just speak'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget, reason: 'no language picker');
    expect(first.texts.single, contains('Greet me'));

    // A softer voice from the call menu.
    await tester.tap(find.byTooltip('Call options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Vaani's voice"));
    await tester.pumpAndSettle();
    expect(find.text('Soft'), findsOneWidget);
    await tester.tap(find.text('Gentle'));
    await tester.pumpAndSettle();
    expect(connector.setups.last.voice, 'Vindemiatrix');
    expect(first.closed, isTrue, reason: 'reconnected with the new voice');
    final link = second;

    link.emit(const LiveHeard('আমার বিয়ে কবে?'));
    await tester.pumpAndSettle();
    expect(find.text('আমার বিয়ে কবে?'), findsOneWidget);
    link.emit(LiveAudio(tone(0.2)));
    link.emit(const LiveSaid('২০২৭ সালে সম্ভাবনা আছে।'));
    link.emit(const LiveTurnDone());
    await tester.pumpAndSettle();
    expect(speaker.played, hasLength(1));

    // Free limit reached: the call goes on in the basic voice, with a note.
    link.emit(const LiveClosed(LiveProblem.quota));
    await tester.pumpAndSettle();
    expect(find.textContaining('free limit'), findsOneWidget);
    expect(find.text('Voice call  ·  basic voice'), findsOneWidget);
    expect(find.text('English'), findsOneWidget, reason: 'the language picker is back');
    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.textContaining('free limit'), findsNothing);

    await tester.tap(find.byIcon(Icons.call_end_rounded));
    await tester.pumpAndSettle();
    expect(find.text('আমার বিয়ে কবে?', findRichText: true), findsOneWidget, reason: 'saved in the chat');
  });
  testWidgets('Vaani is illustrated unless realistic is chosen in More > Settings', (tester) async {
    await openCall(tester, ears: FakeEars(), voice: FakeVoice(), backend: FakeBackend((_) => const Stream.empty()));
    expect(find.byType(VaaniPortrait), findsNothing);
  });

  testWidgets('choosing realistic in More > Settings shows the realistic Vaani in calls', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          aiReportServiceProvider.overrideWithValue(FakeReports()),
          ephemerisProvider.overrideWith((ref) async => eph),
        ],
        child: const GrahavaniApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    expect(find.text("Vaani's look in calls"), findsOneWidget);
    await tester.tap(find.text('Realistic'));
    await tester.pumpAndSettle();
    expect(store.getSetting<String>(SettingKeys.vaaniLook), 'realistic');
    await tester.pumpWidget(const SizedBox());

    await openCall(tester, ears: FakeEars(), voice: FakeVoice(), backend: FakeBackend((_) => const Stream.empty()));
    expect(find.byType(VaaniPortrait), findsOneWidget);
  });
}
