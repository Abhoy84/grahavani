import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/chat_providers.dart';
import '../../data/db/local_store.dart';
import '../../data/providers.dart';
import '../../services/ai_service.dart';
import '../../services/call/call_audio.dart';
import '../../services/call/call_voice.dart';
import '../../services/call/live_link.dart';
import '../../services/call/spoken_text.dart';

/// Speech recognition for the basic voice. Overridden in tests.
final callEarsProvider = Provider.autoDispose<CallEars>((ref) {
  final ears = DeviceCallEars();
  ref.onDispose(ears.release);
  return ears;
});

/// The phone's voice for the basic voice. Overridden in tests.
final callVoiceProvider = Provider.autoDispose<CallVoice>((ref) {
  final voice = DeviceCallVoice();
  ref.onDispose(voice.release);
  return voice;
});

/// Microphone stream for the natural voice. Overridden in tests.
final callMicProvider = Provider.autoDispose<CallMic>((ref) {
  final mic = DeviceCallMic();
  ref.onDispose(mic.release);
  return mic;
});

/// Speaker for the natural voice. Overridden in tests.
final callSpeakerProvider = Provider.autoDispose<CallSpeaker>((ref) {
  final speaker = DeviceCallSpeaker();
  ref.onDispose(speaker.release);
  return speaker;
});

/// Gemini Live, or null without a Divya Kunji. Overridden in tests.
final liveConnectorProvider = Provider<LiveConnector?>((ref) {
  final key = ref.watch(apiKeyProvider);
  return key == null ? null : GeminiLiveConnector(key);
});

enum CallPhase { connecting, listening, thinking, speaking, paused, ended }

/// How Vaani talks.
enum CallMode {
  /// Gemini Live: hears the language by itself, natural voice, stops when
  /// the person talks. The person's voice is sent to Google.
  natural,

  /// The phone's speech recognition and voice: nothing but text leaves the
  /// phone; the language is chosen by hand; interrupt by tapping.
  basic,
}

/// A language the person can speak in (basic voice).
class CallLanguage {
  const CallLanguage(this.localeId, this.label, this.greeting);

  /// speech_to_text locale id.
  final String localeId;
  final String label;
  final String greeting;

  static const english = CallLanguage(
    'en_IN',
    'English',
    'Namaste! I am Vaani. I have your Kundli with me. '
        'What would you like to ask about your chart?',
  );
  static const hindi = CallLanguage(
    'hi_IN',
    'हिंदी',
    'नमस्ते! मैं वाणी हूँ। आपकी कुंडली मेरे सामने है। '
        'अपनी कुंडली के बारे में क्या पूछना चाहेंगे?',
  );
  static const bengali = CallLanguage(
    'bn_IN',
    'বাংলা',
    'নমস্কার! আমি বাণী। আপনার কুণ্ডলী আমার সামনে আছে। '
        'আপনার কুণ্ডলী নিয়ে কী জানতে চান?',
  );

  static const all = [english, hindi, bengali];

  static CallLanguage byId(String? id) => all.firstWhere((l) => l.localeId == id, orElse: () => english);
}

/// Vaani's natural voice: soft female Gemini voices, softest first.
class VaaniVoice {
  const VaaniVoice(this.name, this.label, this.description);

  /// Gemini prebuilt voice name.
  final String name;
  final String label;
  final String description;

  static const soft = VaaniVoice('Achernar', 'Soft', 'Soft and gentle');
  static const gentle = VaaniVoice('Vindemiatrix', 'Gentle', 'Calm and kind');
  static const warm = VaaniVoice('Sulafat', 'Warm', 'Warm and caring');
  static const light = VaaniVoice('Aoede', 'Light', 'Light and airy');

  static const all = [soft, gentle, warm, light];

  static VaaniVoice byName(String? name) => all.firstWhere((v) => v.name == name, orElse: () => soft);
}

class CallState {
  const CallState({
    this.phase = CallPhase.connecting,
    this.mode,
    this.needsChoice = false,
    this.language = CallLanguage.english,
    this.voice = VaaniVoice.soft,
    this.heard = '',
    this.saying = '',
    this.level = 0,
    this.voiceLevel = 0,
    this.words = 0,
    this.muted = false,
    this.problem,
    this.needsSettings = false,
    this.notice,
    this.answered = 0,
  });

  final CallPhase phase;

  /// Null until the engine is chosen.
  final CallMode? mode;

  /// First call: the person chooses between natural and basic voice.
  final bool needsChoice;

  /// Spoken language for the basic voice.
  final CallLanguage language;

  /// Vaani's natural voice.
  final VaaniVoice voice;

  /// What the person said (or is saying) in this turn.
  final String heard;

  /// What Vaani is saying.
  final String saying;

  /// Microphone loudness, 0 to 1.
  final double level;

  /// Loudness of Vaani's natural voice right now (moves the lips).
  final double voiceLevel;

  /// Counts the words spoken by the basic voice (moves the lips).
  final int words;

  final bool muted;

  /// A problem that stops the call (no microphone...).
  final String? problem;
  final bool needsSettings;

  /// A short note, for example after switching to the basic voice.
  final String? notice;

  /// Questions answered in this call.
  final int answered;

  CallState copyWith({
    CallPhase? phase,
    CallMode? Function()? mode,
    bool? needsChoice,
    CallLanguage? language,
    VaaniVoice? voice,
    String? heard,
    String? saying,
    double? level,
    double? voiceLevel,
    int? words,
    bool? muted,
    String? Function()? problem,
    bool? needsSettings,
    String? Function()? notice,
    int? answered,
  }) => CallState(
    phase: phase ?? this.phase,
    mode: mode == null ? this.mode : mode(),
    needsChoice: needsChoice ?? this.needsChoice,
    language: language ?? this.language,
    voice: voice ?? this.voice,
    heard: heard ?? this.heard,
    saying: saying ?? this.saying,
    level: level ?? this.level,
    voiceLevel: voiceLevel ?? this.voiceLevel,
    words: words ?? this.words,
    muted: muted ?? this.muted,
    problem: problem == null ? this.problem : problem(),
    needsSettings: needsSettings ?? this.needsSettings,
    notice: notice == null ? this.notice : notice(),
    answered: answered ?? this.answered,
  );
}

/// Runs a voice call with Vaani.
///
/// Natural voice: microphone audio streams to Gemini Live, which hears the
/// language by itself, answers with a natural voice and stops as soon as
/// the person talks. Basic voice (fallback, or by choice): the phone hears,
/// the chat's Gemini model answers in text, the phone speaks it.
///
/// Every question and answer is saved in the Vaani chat.
class CallController extends Notifier<CallState> {
  bool _started = false;
  bool _greeted = false;

  // Basic voice.
  int _turn = 0;
  final _queue = <String>[];
  Future<void>? _speaking;
  int _silences = 0;

  // Natural voice.
  LiveLink? _link;
  StreamSubscription<LiveEvent>? _linkSub;
  StreamSubscription<Uint8List>? _micSub;
  Timer? _ticker;
  LiveSetup? _setup;
  String? _resumeHandle;
  int _reconnects = 0;
  bool _reconnecting = false;
  bool _turnDone = true;
  bool _saved = false;
  bool _dropAudio = false;
  String _turnHeard = '';
  String _turnSaid = '';

  /// After this many basic-voice turns in a row without words, Vaani waits
  /// for a tap (saves battery, avoids beeping forever).
  static const maxSilences = 2;

  /// While Vaani speaks, quieter microphone sound than this is treated as her
  /// own voice coming back (echo) and not sent; louder sound is the person
  /// talking over her, which interrupts her.
  static const bargeInLevel = 0.045;

  CallEars get _ears => ref.read(callEarsProvider);
  CallVoice get _voice => ref.read(callVoiceProvider);
  CallMic get _mic => ref.read(callMicProvider);
  CallSpeaker get _speaker => ref.read(callSpeakerProvider);
  bool get _live => ref.mounted && state.phase != CallPhase.ended;

  @override
  CallState build() {
    // Keep the audio services alive for the whole call.
    ref.watch(callEarsProvider);
    ref.watch(callVoiceProvider);
    ref.watch(callMicProvider);
    ref.watch(callSpeakerProvider);
    ref.onDispose(_shutdown);
    final store = ref.read(localStoreProvider);
    return CallState(
      language: CallLanguage.byId(store.getSetting<String>(SettingKeys.callLanguage)),
      voice: VaaniVoice.byName(store.getSetting<String>(SettingKeys.callVoiceName)),
    );
  }

  void _shutdown() {
    _turn++;
    _queue.clear();
    _ticker?.cancel();
    _micSub?.cancel();
    _linkSub?.cancel();
    _link?.close();
    _link = null;
  }

  /// Starts the call with the remembered voice, or asks which voice to use.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    if (ref.read(liveConnectorProvider) == null) return _startBasic();
    final saved = ref.read(localStoreProvider).getSetting<String>(SettingKeys.callVoiceMode);
    if (saved == CallMode.basic.name) return _startBasic();
    if (saved == CallMode.natural.name) return _startNatural();
    state = state.copyWith(needsChoice: true, phase: CallPhase.paused);
  }

  /// The person's choice on the first call (remembered).
  Future<void> choose(CallMode mode) async {
    if (!_live) return;
    await ref.read(localStoreProvider).setSetting(SettingKeys.callVoiceMode, mode.name);
    state = state.copyWith(needsChoice: false);
    return mode == CallMode.natural ? _startNatural() : _startBasic();
  }

  /// Switches between natural and basic voice during the call.
  Future<void> switchMode() async {
    if (!_live || state.mode == null) return;
    final next = state.mode == CallMode.natural ? CallMode.basic : CallMode.natural;
    await _stopEngine();
    await ref.read(localStoreProvider).setSetting(SettingKeys.callVoiceMode, next.name);
    state = state.copyWith(notice: () => null, heard: '', saying: '');
    return next == CallMode.natural ? _startNatural() : _startBasic();
  }

  Future<void> _stopEngine() async {
    _turn++;
    _queue.clear();
    if (state.mode == CallMode.basic) {
      await _voice.stop();
      await _ears.cancel();
      await _drain();
    } else if (state.mode == CallMode.natural) {
      await _stopNatural();
    }
  }

  // ---------------------------------------------------------------------
  // Natural voice (Gemini Live)
  // ---------------------------------------------------------------------

  Future<void> _startNatural() async {
    state = state.copyWith(
      mode: () => CallMode.natural,
      phase: CallPhase.connecting,
      problem: () => null,
      needsSettings: false,
    );
    try {
      await _mic.prepare();
    } on HearingException catch (e) {
      return _showProblem(e);
    }
    if (!_live) return;
    await _speaker.prepare();

    String instructions;
    try {
      instructions = await _liveInstructions();
    } on AstrologerException catch (e) {
      state = state.copyWith(phase: CallPhase.paused, problem: () => e.message);
      return;
    }
    _setup = LiveSetup(instructions: instructions, voice: state.voice.name);
    final connector = ref.read(liveConnectorProvider);
    if (connector == null) return _fallBack(const LiveException(LiveProblem.badKey));
    try {
      final link = await connector.connect(_setup!);
      if (!_live || state.mode != CallMode.natural) {
        await link.close();
        return;
      }
      _attach(link);
    } on LiveException catch (e) {
      return _fallBack(e);
    }

    try {
      final audio = await _mic.start();
      _micSub = audio.listen(_onMic);
    } catch (_) {
      return _fallBack(const LiveException(LiveProblem.other, 'microphone'));
    }
    _ticker = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    state = state.copyWith(phase: state.muted ? CallPhase.paused : CallPhase.listening);
    if (!_greeted) {
      _greeted = true;
      _link?.sendText(
        '(The call has just started. Greet me warmly in one short sentence as '
        'Vaani and ask what I would like to know about my chart.)',
      );
    }
  }

  /// Vaani's instructions: who she is, the chart, the conversation so far.
  Future<String> _liveInstructions() async {
    final chat = ref.read(chatProvider.notifier);
    final chart = await chat.chartContext();
    final recent = [
      for (final m in ref.read(chatProvider).messages)
        if (!m.reported) m,
    ];
    final last = recent.length > 8 ? recent.sublist(recent.length - 8) : recent;
    final history = StringBuffer();
    for (final m in last) {
      history.writeln('${m.fromUser ? 'Person' : 'Vaani'}: ${m.text}');
    }
    return '${GeminiAstrologer.systemPrompt(chart, spoken: true)}'
        '\n\nLIVE CONVERSATION\n'
        '- Detect the language the person speaks and always answer in that same language '
        '(Hindi, Bengali, English, Hinglish or any other). If they switch language, switch with them.\n'
        '- Your voice: speak softly and gently, like a kind, calm woman talking to someone she cares '
        'about. A warm, unhurried pace; never loud, harsh or rushed.\n'
        '- Keep answers short and let the person interrupt.\n'
        '- If you did not hear clearly, ask them to repeat.'
        '${last.isEmpty ? '' : '\n\nEARLIER CONVERSATION (most recent last)\n$history'}';
  }

  void _attach(LiveLink link) {
    _link = link;
    _linkSub?.cancel();
    _linkSub = link.events.listen(_onLive);
  }

  void _onMic(Uint8List chunk) {
    if (!_live || state.mode != CallMode.natural) return;
    final level = pcmLevel(chunk);
    final shown = (level * 6).clamp(0.0, 1.0);
    if ((shown - state.level).abs() > 0.05) state = state.copyWith(level: shown);
    if (state.muted || _link == null || _reconnecting) return;
    // While Vaani speaks, quiet sound is her own echo: send silence instead,
    // so she does not interrupt herself. The person talking over her is
    // louder and goes through.
    final send = _speaker.isPlaying && level < bargeInLevel ? Uint8List(chunk.length) : chunk;
    _link!.sendAudio(send);
  }

  void _onLive(LiveEvent e) {
    if (!_live || state.mode != CallMode.natural) return;
    switch (e) {
      case LiveHeard(:final text):
        _openTurn();
        _turnHeard += text;
        state = state.copyWith(heard: _turnHeard.trim());
      case LiveAudio(:final pcm):
        if (_dropAudio) return;
        _speaker.play(pcm);
      case LiveSaid(:final text):
        if (_dropAudio) return;
        _openTurn();
        _turnSaid += text;
        state = state.copyWith(saying: _tail(_turnSaid.trim()));
      case LiveInterrupted():
        unawaited(_speaker.clear());
        _dropAudio = false;
        _saveTurn(partial: true);
        _turnDone = true;
        state = state.copyWith(phase: CallPhase.listening, voiceLevel: 0);
      case LiveTurnDone():
        _dropAudio = false;
        _reconnects = 0;
        if (!_turnDone && _turnHeard.trim().isNotEmpty && _turnSaid.trim().isNotEmpty) {
          state = state.copyWith(answered: state.answered + 1);
        }
        _saveTurn();
        _turnDone = true;
      case LiveResume(:final handle):
        _resumeHandle = handle;
      case LiveGoAway():
        unawaited(_reconnect());
      case LiveClosed(:final problem):
        if (problem == LiveProblem.badKey || problem == LiveProblem.quota) {
          unawaited(_fallBack(LiveException(problem!)));
        } else {
          unawaited(_reconnect());
        }
    }
  }

  /// A new exchange starts with the first words heard or said after the last
  /// one ended.
  void _openTurn() {
    if (!_turnDone) return;
    _turnDone = false;
    _saved = false;
    _turnHeard = '';
    _turnSaid = '';
  }

  static String _tail(String s) {
    const max = 220;
    if (s.length <= max) return s;
    final cut = s.indexOf(' ', s.length - max);
    return '…${s.substring(cut < 0 ? s.length - max : cut + 1)}';
  }

  void _saveTurn({bool partial = false}) {
    if (_saved) return;
    final q = _turnHeard.trim();
    final a = _turnSaid.trim();
    if (q.isEmpty || a.isEmpty) return;
    _saved = true;
    unawaited(ref.read(chatProvider.notifier).addVoiceTurn(q, partial ? '$a …' : a));
  }

  /// Keeps the screen in step with Vaani's voice.
  void _tick() {
    if (!_live || state.mode != CallMode.natural) return;
    final playing = _speaker.isPlaying;
    final CallPhase phase;
    if (playing) {
      phase = CallPhase.speaking;
    } else if (state.muted) {
      phase = CallPhase.paused;
    } else if (state.phase == CallPhase.connecting) {
      phase = CallPhase.connecting;
    } else {
      phase = CallPhase.listening;
    }
    final level = playing ? _speaker.level : 0.0;
    if (phase != state.phase || (level - state.voiceLevel).abs() > 0.01) {
      state = state.copyWith(phase: phase, voiceLevel: level);
    }
  }

  /// The connection ended or will end: continue on a new one.
  Future<void> _reconnect() async {
    if (_reconnecting || !_live || state.mode != CallMode.natural) return;
    if (_reconnects >= 3) return _fallBack(const LiveException(LiveProblem.network));
    _reconnecting = true;
    _reconnects++;
    final old = _link;
    _link = null;
    unawaited(_linkSub?.cancel());
    _linkSub = null;
    await old?.close();
    try {
      final connector = ref.read(liveConnectorProvider);
      if (connector == null || _setup == null) throw const LiveException(LiveProblem.badKey);
      LiveLink link;
      try {
        link = await connector.connect(_setup!.resumingWith(_resumeHandle));
      } on LiveException catch (e) {
        if (_resumeHandle == null || e.problem == LiveProblem.badKey || e.problem == LiveProblem.quota) {
          rethrow;
        }
        // The old session cannot be resumed: start fresh with the chat so far.
        _resumeHandle = null;
        _setup = LiveSetup(instructions: await _liveInstructions(), voice: state.voice.name);
        link = await connector.connect(_setup!);
      }
      if (!_live || state.mode != CallMode.natural) {
        await link.close();
        return;
      }
      _attach(link);
    } on LiveException catch (e) {
      _reconnecting = false;
      return _fallBack(e);
    } on AstrologerException {
      _reconnecting = false;
      return _fallBack(const LiveException(LiveProblem.other));
    }
    _reconnecting = false;
  }

  Future<void> _stopNatural() async {
    _ticker?.cancel();
    _ticker = null;
    // Cancelling stops the events at once; no need to wait for it (this may
    // run inside the link's own event handler).
    unawaited(_micSub?.cancel());
    _micSub = null;
    await _mic.stop();
    unawaited(_linkSub?.cancel());
    _linkSub = null;
    await _link?.close();
    _link = null;
    await _speaker.clear();
    _saveTurn(partial: true);
    _turnDone = true;
  }

  /// Natural voice failed: carry on with the basic voice.
  Future<void> _fallBack(LiveException e) async {
    if (!_live) return;
    await _stopNatural();
    final note = switch (e.problem) {
      LiveProblem.quota => "Natural voice has reached today's free limit, so Vaani is using the basic voice.",
      LiveProblem.badKey => 'Natural voice could not start with this Divya Kunji, so Vaani is using the basic voice.',
      LiveProblem.network => 'The natural-voice connection was lost, so Vaani is using the basic voice.',
      _ => 'Natural voice is not available right now, so Vaani is using the basic voice.',
    };
    state = state.copyWith(notice: () => note, voiceLevel: 0);
    await _startBasic();
  }

  // ---------------------------------------------------------------------
  // Basic voice (phone speech recognition + phone voice)
  // ---------------------------------------------------------------------

  Future<void> _startBasic() async {
    state = state.copyWith(mode: () => CallMode.basic, phase: CallPhase.connecting);
    final turn = _turn;
    try {
      await _voice.prepare();
      await _ears.prepare();
    } on HearingException catch (e) {
      return _showProblem(e);
    }
    if (!_live || turn != _turn) return;
    if (!_greeted) {
      _greeted = true;
      _enqueue([state.language.greeting]);
      await _drain();
      if (!_live || turn != _turn) return;
    }
    unawaited(_listen());
  }

  void _showProblem(HearingException e) {
    if (!_live) return;
    state = state.copyWith(
      phase: CallPhase.paused,
      problem: () => e.message,
      needsSettings: e.problem == HearingProblem.permissionBlocked,
    );
  }

  Future<void> _listen() async {
    if (!_live || state.mode != CallMode.basic) return;
    if (state.muted) {
      state = state.copyWith(phase: CallPhase.paused, level: 0);
      return;
    }
    final turn = ++_turn;
    state = state.copyWith(phase: CallPhase.listening, heard: '', level: 0, problem: () => null, needsSettings: false);
    String? words;
    try {
      words = await _ears.listen(
        localeId: state.language.localeId,
        onWords: (w) {
          if (_live && turn == _turn) state = state.copyWith(heard: w);
        },
        onLevel: (l) {
          if (_live && turn == _turn) state = state.copyWith(level: l);
        },
      );
    } catch (_) {
      words = null;
    }
    if (!_live || turn != _turn) return;
    state = state.copyWith(level: 0);
    if (words == null || words.trim().isEmpty) {
      _silences++;
      if (_silences >= maxSilences) {
        state = state.copyWith(phase: CallPhase.paused, heard: '');
      } else {
        unawaited(_listen());
      }
      return;
    }
    _silences = 0;
    state = state.copyWith(heard: words.trim());
    await _ask(words.trim(), turn);
  }

  Future<void> _ask(String question, int turn) async {
    state = state.copyWith(phase: CallPhase.thinking, saying: '');
    // A typed question (or an interrupted answer) may still be running.
    for (var i = 0; i < 300 && ref.read(chatProvider).busy; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (!_live || turn != _turn) return;
    }

    final feeder = SentenceFeeder();
    final sub = ref.listen<ChatState>(chatProvider, (_, next) {
      final p = next.pending;
      if (p == null || !_live || turn != _turn) return;
      final fresh = feeder.feed(p);
      if (feeder.restarted) {
        // Another model started the answer again: drop what was not yet said.
        _queue.clear();
      }
      _enqueue(fresh);
    });
    try {
      await ref.read(chatProvider.notifier).send(question, spoken: true);
    } finally {
      sub.close();
    }
    if (!_live || turn != _turn) return;

    final chat = ref.read(chatProvider);
    final last = chat.messages.isEmpty ? null : chat.messages.last;
    if (chat.error != null) {
      _enqueue([chat.error!.message]);
    } else if (last != null && !last.fromUser) {
      _enqueue(feeder.finish(last.text));
      state = state.copyWith(answered: state.answered + 1);
    }
    await _drain();
    if (!_live || turn != _turn) return;
    unawaited(_listen());
  }

  void _enqueue(List<String> sentences) {
    if (sentences.isEmpty) return;
    _queue.addAll(sentences);
    _speaking ??= _speakQueue().whenComplete(() => _speaking = null);
  }

  Future<void> _speakQueue() async {
    while (_queue.isNotEmpty && _live) {
      final sentence = _queue.removeAt(0);
      state = state.copyWith(phase: CallPhase.speaking, saying: sentence);
      await _voice.speak(
        sentence,
        language: SpokenText.language(sentence),
        onWord: () {
          if (_live) state = state.copyWith(words: state.words + 1);
        },
      );
    }
    // Still writing the rest of the answer.
    if (_live && state.phase == CallPhase.speaking) {
      state = state.copyWith(phase: CallPhase.thinking);
    }
  }

  Future<void> _drain() async {
    while (_speaking != null) {
      await _speaking;
    }
  }

  // ---------------------------------------------------------------------
  // Controls
  // ---------------------------------------------------------------------

  /// Tap on Vaani: stop talking and listen to the person.
  Future<void> interrupt() async {
    if (!_live || state.needsChoice) return;
    if (state.mode == CallMode.natural) {
      if (_speaker.isPlaying) {
        _dropAudio = true; // Ignore the rest of this answer.
        await _speaker.clear();
        _saveTurn(partial: true);
        _turnDone = true;
      }
      state = state.copyWith(muted: false, phase: CallPhase.listening, voiceLevel: 0);
      return;
    }
    if (state.phase == CallPhase.listening) return;
    _turn++;
    _queue.clear();
    await _voice.stop();
    await _drain();
    _silences = 0;
    if (state.muted) state = state.copyWith(muted: false);
    unawaited(_listen());
  }

  /// Mutes or unmutes the microphone.
  Future<void> toggleMute() async {
    if (!_live || state.mode == null) return;
    final muted = !state.muted;
    state = state.copyWith(muted: muted);
    if (state.mode == CallMode.natural) {
      if (muted) {
        _link?.endAudio();
        if (!_speaker.isPlaying) state = state.copyWith(phase: CallPhase.paused, level: 0);
      } else if (state.phase == CallPhase.paused) {
        state = state.copyWith(phase: CallPhase.listening);
      }
      return;
    }
    if (muted) {
      if (state.phase == CallPhase.listening) {
        _turn++;
        await _ears.cancel();
        state = state.copyWith(phase: CallPhase.paused, level: 0, heard: '');
      }
    } else if (state.phase == CallPhase.paused) {
      _silences = 0;
      unawaited(_listen());
    }
  }

  /// Switches the language the person speaks in (basic voice).
  Future<void> setLanguage(CallLanguage language) async {
    if (!_live || language.localeId == state.language.localeId) return;
    state = state.copyWith(language: language);
    await ref.read(localStoreProvider).setSetting(SettingKeys.callLanguage, language.localeId);
    if (state.mode == CallMode.basic && state.phase == CallPhase.listening) {
      _turn++;
      await _ears.cancel();
      _silences = 0;
      unawaited(_listen());
    }
  }

  /// Ends the call.
  Future<void> end() async {
    if (state.phase == CallPhase.ended) return;
    final mode = state.mode;
    _turn++;
    _queue.clear();
    state = state.copyWith(phase: CallPhase.ended, level: 0, voiceLevel: 0);
    if (mode == CallMode.natural) {
      await _stopNatural();
    } else {
      await _voice.stop();
      await _ears.cancel();
    }
  }

  /// Changes Vaani's natural voice (remembered). During a natural-voice call
  /// she reconnects with the new voice and says a line in it.
  Future<void> setVoice(VaaniVoice voice) async {
    if (!_live || voice.name == state.voice.name) return;
    state = state.copyWith(voice: voice);
    await ref.read(localStoreProvider).setSetting(SettingKeys.callVoiceName, voice.name);
    if (state.mode != CallMode.natural || state.problem != null) return;
    await _stopNatural();
    state = state.copyWith(heard: '', saying: '');
    await _startNatural();
    _link?.sendText(
      '(I changed your voice. Say one short, gentle sentence in your new voice, '
      'in the language we were speaking, and ask what I would like to know.)',
    );
  }

  /// Hides the notice.
  void dismissNotice() {
    if (ref.mounted && state.notice != null) state = state.copyWith(notice: () => null);
  }

  /// Opens the phone settings for a blocked microphone.
  Future<void> openSettings() => _ears.openSettings();

  /// Tries again after a problem was fixed.
  Future<void> retry() async {
    if (!_live) return;
    state = state.copyWith(phase: CallPhase.connecting, problem: () => null, needsSettings: false);
    return state.mode == CallMode.natural ? _startNatural() : _startBasic();
  }
}

final callProvider = NotifierProvider.autoDispose<CallController, CallState>(CallController.new);
