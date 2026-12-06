import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/data/chat_providers.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/features/call/call_controller.dart';
import 'package:grahavani/services/ai_service.dart';
import 'package:grahavani/services/call/call_audio.dart';
import 'package:grahavani/services/call/call_voice.dart';
import 'package:grahavani/services/call/live_link.dart';
import 'package:hive_ce/hive_ce.dart';

import '../support/test_profile.dart';
import 'chat_notifier_test.dart' show FakeBackend, FakeReports;

/// Hears the given answers in order (null = silence); then waits until
/// cancelled, like a person who says nothing more.
class FakeEars implements CallEars {
  FakeEars([List<String?>? answers]) : answers = answers ?? [];

  final List<String?> answers;
  HearingException? problem;
  final locales = <String>[];
  int cancels = 0;
  bool released = false;
  Completer<String?>? _waiting;

  bool get waiting => _waiting != null && !_waiting!.isCompleted;

  @override
  Future<void> prepare() async {
    if (problem != null) throw problem!;
  }

  @override
  Future<String?> listen({
    required String localeId,
    required void Function(String words) onWords,
    void Function(double level)? onLevel,
  }) async {
    locales.add(localeId);
    if (answers.isNotEmpty) {
      final a = answers.removeAt(0);
      if (a != null) onWords(a);
      onLevel?.call(0.6);
      return a;
    }
    _waiting = Completer<String?>();
    return _waiting!.future;
  }

  /// The person says [words] while the call is waiting for them.
  void say(String words) => _waiting!.complete(words);

  @override
  Future<void> cancel() async {
    cancels++;
    if (waiting) _waiting!.complete(null);
  }

  @override
  void release() => released = true;

  @override
  Future<void> openSettings() async {}
}

class FakeVoice implements CallVoice {
  final spoken = <({String text, String language})>[];
  int stops = 0;

  @override
  Future<void> prepare() async {}

  @override
  Future<void> speak(String text, {required String language, VoidCallback? onWord}) async {
    spoken.add((text: text, language: language));
    onWord?.call();
    onWord?.call();
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Future<void> stop() async => stops++;

  @override
  void release() {}
}

/// The microphone: the test pushes audio chunks.
class FakeMic implements CallMic {
  HearingException? problem;
  StreamController<Uint8List>? _audio;
  int stops = 0;

  bool get running => _audio != null && !_audio!.isClosed;

  @override
  Future<void> prepare() async {
    if (problem != null) throw problem!;
  }

  @override
  Future<Stream<Uint8List>> start() async {
    _audio = StreamController<Uint8List>();
    return _audio!.stream;
  }

  void hear(Uint8List pcm) => _audio!.add(pcm);

  @override
  Future<void> stop() async {
    stops++;
    unawaited(_audio?.close());
  }

  @override
  void release() {}
}

class FakeSpeaker implements CallSpeaker {
  final played = <Uint8List>[];
  int clears = 0;
  bool playing = false;

  @override
  Future<void> prepare() async {}

  @override
  void play(Uint8List pcm) {
    played.add(pcm);
    playing = true;
  }

  @override
  Future<void> clear() async {
    clears++;
    playing = false;
  }

  @override
  bool get isPlaying => playing;

  @override
  double get level => playing ? 0.1 : 0;

  @override
  void release() {}
}

class FakeLink implements LiveLink {
  final _events = StreamController<LiveEvent>.broadcast();
  final audio = <Uint8List>[];
  final texts = <String>[];
  int audioEnds = 0;
  bool closed = false;

  @override
  Stream<LiveEvent> get events => _events.stream;

  @override
  String get model => 'fake-live';

  /// The server sends [e].
  void emit(LiveEvent e) => _events.add(e);

  @override
  void sendAudio(Uint8List pcm) => audio.add(pcm);

  @override
  void endAudio() => audioEnds++;

  @override
  void sendText(String text) => texts.add(text);

  @override
  Future<void> close() async {
    closed = true;
  }
}

/// Answers each connect with the next link or exception.
class FakeConnector implements LiveConnector {
  FakeConnector(this.results);

  final List<Object> results;
  final setups = <LiveSetup>[];

  @override
  Future<LiveLink> connect(LiveSetup setup) async {
    setups.add(setup);
    final r = results.removeAt(0);
    if (r is LiveException) throw r;
    return r as LiveLink;
  }
}

/// [n] samples of 16-bit PCM at a steady [amplitude] (0 to 1).
Uint8List tone(double amplitude, [int n = 320]) {
  final b = ByteData(n * 2);
  for (var i = 0; i < n; i++) {
    b.setInt16(i * 2, ((i.isEven ? 1 : -1) * amplitude * 32767).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

/// Streams [text] in small pieces; each event is the whole answer so far.
Stream<String> _stream(String text) async* {
  for (var i = 6; i < text.length; i += 6) {
    yield text.substring(0, i);
    await Future<void>.delayed(Duration.zero);
  }
  yield text;
}

void main() {
  late Directory dir;
  late LocalStore store;
  late Ephemeris eph;

  setUpAll(() {
    TimezoneService.ensureInitialized();
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
  });

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('grahavani_call');
    store = await LocalStore.openAt(dir.path);
    await store.saveProfile(testProfile());
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  ProviderContainer container(
    AstrologerBackend backend,
    FakeEars ears,
    FakeVoice voice, {
    LiveConnector? live,
    FakeMic? mic,
    FakeSpeaker? speaker,
  }) {
    final c = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        astrologerBackendProvider.overrideWithValue(backend),
        aiReportServiceProvider.overrideWithValue(FakeReports()),
        ephemerisProvider.overrideWith((ref) async => eph),
        callEarsProvider.overrideWith((ref) => ears),
        callVoiceProvider.overrideWith((ref) => voice),
        callMicProvider.overrideWith((ref) => mic ?? FakeMic()),
        callSpeakerProvider.overrideWith((ref) => speaker ?? FakeSpeaker()),
        liveConnectorProvider.overrideWithValue(live),
      ],
    );
    // Keep the auto-dispose call alive, as the call screen does.
    c.listen(callProvider, (_, _) {});
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() => pumpEventQueue(times: 200);

  test('greets, hears a question, speaks the answer sentence by sentence, listens again', () async {
    final backend = FakeBackend((_) => _stream('Your Jupiter is strong. Marriage looks likely in 2027. Be patient.'));
    final ears = FakeEars(['When will I marry?']);
    final voice = FakeVoice();
    final c = container(backend, ears, voice);

    await c.read(callProvider.notifier).start();
    await settle();

    expect(voice.spoken.map((s) => s.text), [
      CallLanguage.english.greeting,
      'Your Jupiter is strong.',
      'Marriage looks likely in 2027.',
      'Be patient.',
    ]);
    expect(voice.spoken.every((s) => s.language == 'en-IN'), isTrue);
    // Asked through the chat, in the short spoken style.
    expect(backend.questions, ['When will I marry?']);
    expect(backend.spoken, [true]);
    final chat = c.read(chatProvider);
    expect(chat.messages.map((m) => m.text), [
      'When will I marry?',
      'Your Jupiter is strong. Marriage looks likely in 2027. Be patient.',
    ]);
    expect(store.loadChat('p1').length, 2);

    final s = c.read(callProvider);
    expect(s.phase, CallPhase.listening, reason: 'listens for the next question');
    expect(s.answered, 1);
    expect(s.words, greaterThan(0), reason: 'word events move the lips');
    expect(ears.locales, ['en_IN', 'en_IN']);
  });

  test('two silences in a row pause the call; a tap listens again', () async {
    final ears = FakeEars([null, null]);
    final voice = FakeVoice();
    final c = container(FakeBackend((_) => _stream('x')), ears, voice);

    await c.read(callProvider.notifier).start();
    await settle();
    expect(c.read(callProvider).phase, CallPhase.paused);
    expect(ears.locales.length, 2);

    await c.read(callProvider.notifier).interrupt();
    await settle();
    expect(c.read(callProvider).phase, CallPhase.listening);
    expect(ears.waiting, isTrue);
  });

  test('tapping while Vaani speaks stops her and listens', () async {
    final gate = Completer<void>();
    final backend = FakeBackend((_) async* {
      yield 'First sentence here. ';
      await gate.future;
      yield 'First sentence here. Never spoken.';
    });
    final ears = FakeEars(['Tell me about my career']);
    final voice = FakeVoice();
    final c = container(backend, ears, voice);
    final n = c.read(callProvider.notifier);

    await n.start();
    await settle();
    expect(voice.spoken.last.text, 'First sentence here.');

    await n.interrupt();
    await settle();
    expect(voice.stops, greaterThan(0));
    expect(c.read(callProvider).phase, CallPhase.listening);

    gate.complete();
    await settle();
    expect(voice.spoken.map((s) => s.text), isNot(contains('Never spoken.')));
    // The full answer is still saved in the chat.
    expect(c.read(chatProvider).messages.last.text, 'First sentence here. Never spoken.');
  });

  test('a failed answer is spoken and the call goes on', () async {
    final backend = FakeBackend((_) => Stream.error(const AstrologerException(AstrologerMessages.offline)));
    final ears = FakeEars(['Will I travel?']);
    final voice = FakeVoice();
    final c = container(backend, ears, voice);

    await c.read(callProvider.notifier).start();
    await settle();
    expect(voice.spoken.last.text, AstrologerMessages.offline);
    expect(c.read(callProvider).phase, CallPhase.listening);
  });

  test('a blocked microphone is explained with a Settings button and no greeting', () async {
    final ears = FakeEars()..problem = const HearingException(HearingProblem.permissionBlocked);
    final voice = FakeVoice();
    final c = container(FakeBackend((_) => _stream('x')), ears, voice);

    await c.read(callProvider.notifier).start();
    await settle();
    final s = c.read(callProvider);
    expect(s.phase, CallPhase.paused);
    expect(s.problem, contains('blocked'));
    expect(s.needsSettings, isTrue);
    expect(voice.spoken, isEmpty);

    // Fixed in settings: try again starts the call.
    ears.problem = null;
    await c.read(callProvider.notifier).retry();
    await settle();
    expect(c.read(callProvider).problem, isNull);
    expect(voice.spoken.single.text, CallLanguage.english.greeting);
    expect(c.read(callProvider).phase, CallPhase.listening);
  });

  test('mute stops listening; unmute listens again', () async {
    final ears = FakeEars();
    final c = container(FakeBackend((_) => _stream('x')), ears, FakeVoice());
    final n = c.read(callProvider.notifier);

    await n.start();
    await settle();
    expect(ears.waiting, isTrue);

    await n.toggleMute();
    await settle();
    expect(c.read(callProvider).phase, CallPhase.paused);
    expect(c.read(callProvider).muted, isTrue);
    expect(ears.waiting, isFalse);

    await n.toggleMute();
    await settle();
    expect(c.read(callProvider).phase, CallPhase.listening);
    expect(ears.waiting, isTrue);
  });

  test('the chosen language is remembered and used for listening and the greeting', () async {
    final ears = FakeEars();
    final voice = FakeVoice();
    final c = container(FakeBackend((_) => _stream('x')), ears, voice);
    final n = c.read(callProvider.notifier);

    await n.start();
    await settle();
    await n.setLanguage(CallLanguage.hindi);
    await settle();
    expect(ears.locales.last, 'hi_IN');
    expect(store.getSetting<String>(SettingKeys.callLanguage), 'hi_IN');
    await n.end();

    // A new call starts in Hindi, greeting with a Hindi voice.
    final ears2 = FakeEars();
    final voice2 = FakeVoice();
    final c2 = container(FakeBackend((_) => _stream('x')), ears2, voice2);
    await c2.read(callProvider.notifier).start();
    await settle();
    expect(voice2.spoken.single.text, CallLanguage.hindi.greeting);
    expect(voice2.spoken.single.language, 'hi-IN');
    expect(ears2.locales, ['hi_IN']);
  });

  test('ending the call stops the voice and the microphone', () async {
    final ears = FakeEars();
    final voice = FakeVoice();
    final c = container(FakeBackend((_) => _stream('x')), ears, voice);
    final n = c.read(callProvider.notifier);

    await n.start();
    await settle();
    await n.end();
    await settle();
    expect(c.read(callProvider).phase, CallPhase.ended);
    expect(voice.stops, greaterThan(0));
    expect(ears.waiting, isFalse);
  });

  group('natural voice (Gemini Live)', () {
    late FakeEars ears;
    late FakeVoice voice;
    late FakeMic mic;
    late FakeSpeaker speaker;

    setUp(() {
      ears = FakeEars();
      voice = FakeVoice();
      mic = FakeMic();
      speaker = FakeSpeaker();
    });

    ProviderContainer live(FakeConnector connector) => container(
      FakeBackend((_) => _stream('typed answer')),
      ears,
      voice,
      live: connector,
      mic: mic,
      speaker: speaker,
    );

    /// Starts a natural-voice call (choosing it on the first call).
    Future<(ProviderContainer, CallController)> started(FakeConnector connector) async {
      final c = live(connector);
      final n = c.read(callProvider.notifier);
      await n.start();
      await settle();
      await n.choose(CallMode.natural);
      await settle();
      return (c, n);
    }

    test('the first call asks which voice; natural is remembered and greets', () async {
      final link = FakeLink();
      final connector = FakeConnector([link]);
      final c = live(connector);
      final n = c.read(callProvider.notifier);

      await n.start();
      await settle();
      expect(c.read(callProvider).needsChoice, isTrue);
      expect(connector.setups, isEmpty, reason: 'nothing is sent before the choice');

      await n.choose(CallMode.natural);
      await settle();
      final s = c.read(callProvider);
      expect(s.needsChoice, isFalse);
      expect(s.mode, CallMode.natural);
      expect(s.phase, CallPhase.listening);
      expect(store.getSetting<String>(SettingKeys.callVoiceMode), 'natural');
      // Vaani knows the chart and the live rules; the call opens with a greeting.
      final instructions = connector.setups.single.instructions;
      expect(instructions, contains('Vaani'));
      expect(instructions, contains('LIVE CONVERSATION'));
      expect(instructions, contains('VOICE CALL'));
      expect(link.texts.single, contains('Greet me'));
      link.emit(const LiveSaid('Namaste, I am Vaani.'));
      link.emit(const LiveTurnDone());
      await settle();
      expect(c.read(callProvider).answered, 0, reason: 'the greeting is not an answer');
      expect(c.read(chatProvider).messages, isEmpty);
      expect(voice.spoken, isEmpty, reason: 'the phone voice is not used');
    });

    test('a remembered choice starts that voice without asking', () async {
      await store.setSetting(SettingKeys.callVoiceMode, 'basic');
      final connector = FakeConnector([FakeLink()]);
      final c = live(connector);
      await c.read(callProvider.notifier).start();
      await settle();
      expect(c.read(callProvider).needsChoice, isFalse);
      expect(c.read(callProvider).mode, CallMode.basic);
      expect(connector.setups, isEmpty);
      expect(voice.spoken.single.text, CallLanguage.english.greeting);
    });

    test('the microphone streams to Gemini; quiet echo while Vaani speaks is sent as silence', () async {
      final link = FakeLink();
      final (c, _) = await started(FakeConnector([link]));

      mic.hear(tone(0.01));
      await settle();
      expect(link.audio.last.any((b) => b != 0), isTrue, reason: 'not speaking: sent as heard');

      speaker.playing = true;
      mic.hear(tone(0.01));
      await settle();
      expect(link.audio.last.every((b) => b == 0), isTrue, reason: 'her own echo is muted');
      expect(link.audio.last.length, 640);

      mic.hear(tone(0.3));
      await settle();
      expect(link.audio.last.any((b) => b != 0), isTrue, reason: 'the person talking over her goes through');
      expect(c.read(callProvider).level, greaterThan(0));
    });

    test('a question and spoken answer play, show as captions and are saved in the chat', () async {
      final link = FakeLink();
      final (c, _) = await started(FakeConnector([link]));

      link.emit(const LiveHeard('मेरी शादी '));
      link.emit(const LiveHeard('कब होगी?'));
      await settle();
      expect(c.read(callProvider).heard, 'मेरी शादी कब होगी?');

      link.emit(LiveAudio(tone(0.2)));
      link.emit(const LiveSaid('गुरु आपके सातवें भाव को देख रहे हैं।'));
      link.emit(const LiveSaid(' 2027 अच्छा है।'));
      await settle();
      expect(speaker.played, hasLength(1));
      expect(c.read(callProvider).saying, 'गुरु आपके सातवें भाव को देख रहे हैं। 2027 अच्छा है।');

      link.emit(const LiveTurnDone());
      await settle();
      expect(c.read(callProvider).answered, 1);
      expect(c.read(chatProvider).messages.map((m) => m.text), [
        'मेरी शादी कब होगी?',
        'गुरु आपके सातवें भाव को देख रहे हैं। 2027 अच्छा है।',
      ]);
      expect(store.loadChat('p1').length, 2);
    });

    test('when the person talks over Vaani she stops at once; the partial answer is saved', () async {
      final link = FakeLink();
      final (c, _) = await started(FakeConnector([link]));

      link.emit(const LiveHeard('Tell me about my career'));
      link.emit(LiveAudio(tone(0.2)));
      link.emit(const LiveSaid('Your tenth house is strong'));
      await settle();
      link.emit(const LiveInterrupted());
      await settle();

      expect(speaker.clears, greaterThan(0));
      expect(speaker.playing, isFalse);
      expect(c.read(callProvider).phase, CallPhase.listening);
      expect(c.read(chatProvider).messages.last.text, 'Your tenth house is strong …');

      // The next question is a new turn.
      link.emit(const LiveHeard('And money?'));
      link.emit(const LiveSaid('Money grows after 2026.'));
      link.emit(const LiveTurnDone());
      await settle();
      expect(c.read(chatProvider).messages.map((m) => m.text).skip(2), ['And money?', 'Money grows after 2026.']);
    });

    test('a tap on Vaani silences the rest of her answer', () async {
      final link = FakeLink();
      final (c, n) = await started(FakeConnector([link]));

      link.emit(const LiveHeard('Hello'));
      link.emit(LiveAudio(tone(0.2)));
      await settle();
      await n.interrupt();
      link.emit(LiveAudio(tone(0.2)));
      link.emit(const LiveSaid('dropped'));
      await settle();
      expect(speaker.played, hasLength(1), reason: 'audio after the tap is dropped');
      expect(c.read(callProvider).saying, isNot(contains('dropped')));

      link.emit(const LiveTurnDone());
      link.emit(const LiveHeard('Next'));
      link.emit(LiveAudio(tone(0.2)));
      await settle();
      expect(speaker.played, hasLength(2), reason: 'the next answer plays again');
    });

    test('out of free quota: the call carries on with the basic voice and says why', () async {
      final link = FakeLink();
      final (c, _) = await started(FakeConnector([link]));

      link.emit(const LiveClosed(LiveProblem.quota));
      await settle();
      final s = c.read(callProvider);
      expect(s.mode, CallMode.basic);
      expect(s.notice, contains('free limit'));
      expect(s.phase, CallPhase.listening);
      expect(link.closed, isTrue);
      expect(mic.stops, greaterThan(0));
      expect(ears.waiting, isTrue);
      expect(voice.spoken, isEmpty, reason: 'Vaani already greeted in this call');

      c.read(callProvider.notifier).dismissNotice();
      expect(c.read(callProvider).notice, isNull);
    });

    test('no live model available at the start: basic voice greets instead', () async {
      final (c, _) = await started(FakeConnector([const LiveException(LiveProblem.model, 'not found')]));
      final s = c.read(callProvider);
      expect(s.mode, CallMode.basic);
      expect(s.notice, contains('not available'));
      expect(voice.spoken.single.text, CallLanguage.english.greeting);
    });

    test('when the server rotates the connection the conversation resumes', () async {
      final first = FakeLink();
      final second = FakeLink();
      final connector = FakeConnector([first, second]);
      final (c, _) = await started(connector);

      first.emit(const LiveResume('handle-1'));
      first.emit(const LiveGoAway());
      await settle();
      expect(first.closed, isTrue);
      expect(connector.setups.last.resumeHandle, 'handle-1');

      second.emit(const LiveHeard('Still there?'));
      await settle();
      expect(c.read(callProvider).heard, 'Still there?');
      expect(c.read(callProvider).mode, CallMode.natural);
      mic.hear(tone(0.2));
      await settle();
      expect(second.audio, isNotEmpty);
      expect(second.texts, isEmpty, reason: 'no second greeting');
    });

    test('mute tells Gemini the audio stopped and sends nothing', () async {
      final link = FakeLink();
      final (c, n) = await started(FakeConnector([link]));
      await n.toggleMute();
      expect(link.audioEnds, 1);
      expect(c.read(callProvider).phase, CallPhase.paused);
      mic.hear(tone(0.3));
      await settle();
      expect(link.audio, isEmpty);
    });

    test('switching to the basic voice during the call', () async {
      final link = FakeLink();
      final (c, n) = await started(FakeConnector([link]));
      await n.switchMode();
      await settle();
      expect(c.read(callProvider).mode, CallMode.basic);
      expect(link.closed, isTrue);
      expect(store.getSetting<String>(SettingKeys.callVoiceMode), 'basic');
      expect(ears.waiting, isTrue);
    });

    test('a soft voice by default; a new voice is remembered and used at once', () async {
      final first = FakeLink();
      final second = FakeLink();
      final connector = FakeConnector([first, second]);
      final (c, n) = await started(connector);
      expect(connector.setups.first.voice, 'Achernar');
      expect(connector.setups.first.instructions, contains('softly and gently'));

      await n.setVoice(VaaniVoice.warm);
      await settle();
      expect(store.getSetting<String>(SettingKeys.callVoiceName), 'Sulafat');
      expect(first.closed, isTrue);
      expect(connector.setups.last.voice, 'Sulafat');
      expect(second.texts.single, contains('new voice'), reason: 'she speaks a line in the new voice');
      expect(c.read(callProvider).mode, CallMode.natural);
      expect(c.read(callProvider).voice, VaaniVoice.warm);
    });

    test('the remembered voice is used on the next call', () async {
      await store.setSetting(SettingKeys.callVoiceName, 'Vindemiatrix');
      final connector = FakeConnector([FakeLink()]);
      final (c, _) = await started(connector);
      expect(c.read(callProvider).voice, VaaniVoice.gentle);
      expect(connector.setups.single.voice, 'Vindemiatrix');
    });

    test('ending the call closes the connection and the microphone', () async {
      final link = FakeLink();
      final (c, n) = await started(FakeConnector([link]));
      await n.end();
      expect(c.read(callProvider).phase, CallPhase.ended);
      expect(link.closed, isTrue);
      expect(mic.running, isFalse);
    });
  });
}
