import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'call_audio.dart';

/// Why the call cannot hear the person.
enum HearingProblem { permissionDenied, permissionBlocked, unavailable }

class HearingException implements Exception {
  const HearingException(this.problem);

  final HearingProblem problem;

  String get message => switch (problem) {
    HearingProblem.permissionDenied => 'Vaani needs the microphone to hear your question.',
    HearingProblem.permissionBlocked =>
      'Microphone access is blocked for Grahavani. Allow it in Settings to talk to Vaani.',
    HearingProblem.unavailable =>
      'Speech recognition is not available on this phone. '
          'Installing or updating the Google app usually fixes this.',
  };

  @override
  String toString() => message;
}

/// Listens for one spoken question. Swappable for tests.
abstract interface class CallEars {
  /// Asks for the microphone and gets speech recognition ready.
  /// Throws [HearingException].
  Future<void> prepare();

  /// Listens until the person stops talking. Returns what was said, or null
  /// when nothing was understood. [onWords] gets the words so far,
  /// [onLevel] the loudness (0 to 1).
  Future<String?> listen({
    required String localeId,
    required void Function(String words) onWords,
    void Function(double level)? onLevel,
  });

  /// Stops listening; [listen] returns null.
  Future<void> cancel();

  /// Lets go of the speech service (the chat's microphone can use it again).
  void release();

  /// Opens the app's settings page (for a blocked permission).
  Future<void> openSettings();
}

/// Speaks Vaani's sentences. Swappable for tests.
abstract interface class CallVoice {
  Future<void> prepare();

  /// Speaks [text] in [language] (BCP-47, for example hi-IN). Completes when
  /// finished or stopped. [onWord] is called as each word starts, where the
  /// phone's voice engine reports it.
  Future<void> speak(String text, {required String language, VoidCallback? onWord});

  Future<void> stop();

  void release();
}

/// [CallEars] using the phone's speech recognition (speech_to_text).
class DeviceCallEars implements CallEars {
  final SpeechToText _stt = SpeechToText();
  Completer<String?>? _turn;
  String _words = '';

  // The chat's microphone shares the speech service; its listeners are put
  // back after the call.
  SpeechStatusListener? _oldStatus;
  SpeechErrorListener? _oldError;
  bool _hooked = false;

  @override
  Future<void> prepare() async {
    await ensureMicrophone();

    bool ok;
    try {
      ok = await _stt.initialize();
    } catch (_) {
      ok = false;
    }
    if (!ok) throw const HearingException(HearingProblem.unavailable);
    if (!_hooked) {
      _oldStatus = _stt.statusListener;
      _oldError = _stt.errorListener;
      _hooked = true;
    }
    _stt.statusListener = _onStatus;
    _stt.errorListener = _onError;
  }

  void _onStatus(String status) {
    if (status == SpeechToText.doneStatus) _finish(_words);
  }

  void _onError(SpeechRecognitionError e) {
    debugPrint('Call speech error: ${e.errorMsg}');
    _finish(_words);
  }

  void _finish(String? words) {
    final t = _turn;
    if (t == null || t.isCompleted) return;
    final w = words?.trim();
    t.complete(w == null || w.isEmpty ? null : w);
  }

  @override
  Future<String?> listen({
    required String localeId,
    required void Function(String words) onWords,
    void Function(double level)? onLevel,
  }) async {
    if (_turn != null && !_turn!.isCompleted) _finish(null);
    final turn = _turn = Completer<String?>();
    _words = '';
    try {
      await _stt.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 45),
        pauseFor: const Duration(milliseconds: 2500),
        onSoundLevelChange: onLevel == null
            // Android reports about -2..10 dB, iOS 0..1-ish.
            ? null
            : (db) => onLevel(((db + 2) / 12).clamp(0.0, 1.0)),
        onResult: (r) {
          _words = r.recognizedWords;
          onWords(_words);
          if (r.finalResult) _finish(_words);
        },
        listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: true, listenMode: ListenMode.dictation),
      );
    } catch (e) {
      debugPrint('Call listen failed: $e');
      _finish(null);
    }
    // Safety net in case the speech service never reports the end.
    return turn.future.timeout(
      const Duration(seconds: 50),
      onTimeout: () {
        _stt.cancel();
        final w = _words.trim();
        return w.isEmpty ? null : w;
      },
    );
  }

  @override
  Future<void> cancel() async {
    _finish(null);
    await _stt.cancel();
  }

  @override
  void release() {
    _finish(null);
    _stt.cancel();
    if (_hooked) {
      _stt.statusListener = _oldStatus;
      _stt.errorListener = _oldError;
      _hooked = false;
    }
  }

  @override
  Future<void> openSettings() => openAppSettings();
}

/// [CallVoice] using the phone's own text-to-speech voices (flutter_tts).
class DeviceCallVoice implements CallVoice {
  final FlutterTts _tts = FlutterTts();
  Completer<void>? _done;
  VoidCallback? _onWord;
  String? _language;
  final _available = <String, bool>{};

  @override
  Future<void> prepare() async {
    _tts.setStartHandler(() {});
    _tts.setCompletionHandler(_complete);
    _tts.setCancelHandler(_complete);
    _tts.setErrorHandler((_) => _complete());
    _tts.setProgressHandler((_, _, _, _) => _onWord?.call());
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playAndRecord, [
          IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
        ], IosTextToSpeechAudioMode.voicePrompt);
      }
      // A soft, calm, unhurried voice for Vaani.
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.08);
      await _tts.setVolume(1);
    } catch (e) {
      debugPrint('TTS setup: $e');
    }
  }

  void _complete() {
    final d = _done;
    if (d != null && !d.isCompleted) d.complete();
  }

  Future<void> _useLanguage(String language) async {
    if (_language == language) return;
    for (final candidate in [language, 'en-IN', 'en-US']) {
      final ok = _available[candidate] ??= await _isAvailable(candidate);
      if (ok) {
        await _tts.setLanguage(candidate);
        await _useWomansVoice(candidate);
        _language = language;
        return;
      }
    }
    _language = language; // Leave the engine's default voice.
  }

  /// Picks a woman's voice for [language] where the phone says which voices
  /// are female (iOS reports it; Samsung names them SMTf..). Otherwise the
  /// engine's default voice for the language stays.
  Future<void> _useWomansVoice(String language) async {
    try {
      final voices = await _tts.getVoices;
      if (voices is! List) return;
      final pick = pickWomansVoice([
        for (final v in voices)
          if (v is Map) {for (final e in v.entries) '${e.key}': '${e.value}'},
      ], language);
      if (pick != null) await _tts.setVoice({'name': pick['name']!, 'locale': pick['locale']!});
    } catch (e) {
      debugPrint('TTS voice: $e');
    }
  }

  Future<bool> _isAvailable(String language) async {
    try {
      final r = await _tts.isLanguageAvailable(language);
      return r == true || r == 1;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> speak(String text, {required String language, VoidCallback? onWord}) async {
    _complete();
    final done = _done = Completer<void>();
    _onWord = onWord;
    try {
      await _useLanguage(language);
      final r = await _tts.speak(text);
      if (r != 1 && r != null) _complete();
    } catch (e) {
      debugPrint('TTS speak: $e');
      _complete();
    }
    // Safety net: never wait forever for an engine that does not report back.
    final limit = Duration(milliseconds: 4000 + text.length * 130);
    await done.future.timeout(limit, onTimeout: () {});
    _onWord = null;
  }

  @override
  Future<void> stop() async {
    _complete();
    try {
      await _tts.stop();
    } catch (_) {}
  }

  @override
  void release() {
    _complete();
    _tts.stop();
  }
}

/// The best woman's voice among the phone's [voices] (maps with name, locale
/// and sometimes gender) for [language], or null when none is known to be
/// female.
Map<String, String>? pickWomansVoice(List<Map<String, String>> voices, String language) {
  String norm(String s) => s.toLowerCase().replaceAll('_', '-');
  final want = norm(language);
  Map<String, String>? best;
  var bestScore = 0;
  for (final v in voices) {
    final name = v['name'] ?? '';
    final locale = v['locale'] ?? '';
    if (name.isEmpty || norm(locale) != want) continue;
    final n = name.toLowerCase();
    final gender = (v['gender'] ?? '').toLowerCase();
    var score = 0;
    if (gender == 'female' || n.contains('female') || name.contains('SMTf')) score += 10;
    if (gender == 'male' || (n.contains('male') && !n.contains('female')) || name.contains('SMTm')) score -= 10;
    if (score <= 0) continue;
    // Better quality where reported (iOS: enhanced / premium).
    final q = (v['quality'] ?? '').toLowerCase();
    if (q.contains('enhanced') || q.contains('premium') || q.contains('high')) score += 2;
    if (score > bestScore) {
      bestScore = score;
      best = {'name': name, 'locale': locale};
    }
  }
  return best;
}
