import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Something that happened in a live voice session.
sealed class LiveEvent {
  const LiveEvent();
}

/// A piece of Vaani's voice: 16-bit little-endian PCM, 24 kHz, mono.
class LiveAudio extends LiveEvent {
  const LiveAudio(this.pcm);
  final Uint8List pcm;
}

/// More of what the person said (transcript).
class LiveHeard extends LiveEvent {
  const LiveHeard(this.text);
  final String text;
}

/// More of what Vaani is saying (transcript).
class LiveSaid extends LiveEvent {
  const LiveSaid(this.text);
  final String text;
}

/// The person started talking: stop playing Vaani's voice now.
class LiveInterrupted extends LiveEvent {
  const LiveInterrupted();
}

/// Vaani finished her answer.
class LiveTurnDone extends LiveEvent {
  const LiveTurnDone();
}

/// The server will close the connection soon; reconnect with [LiveResume].
class LiveGoAway extends LiveEvent {
  const LiveGoAway();
}

/// A handle to continue this conversation on a new connection.
class LiveResume extends LiveEvent {
  const LiveResume(this.handle);
  final String handle;
}

/// The connection closed. [problem] is null for a normal close.
class LiveClosed extends LiveEvent {
  const LiveClosed([this.problem]);
  final LiveProblem? problem;
}

enum LiveProblem {
  /// The API key was rejected.
  badKey,

  /// Free limit or rate limit reached.
  quota,

  /// The model (or a setting) is not available.
  model,

  /// No connection.
  network,

  other,
}

class LiveException implements Exception {
  const LiveException(this.problem, [this.detail = '']);

  final LiveProblem problem;
  final String detail;

  @override
  String toString() => 'LiveException($problem: $detail)';
}

/// What a live session needs to start.
class LiveSetup {
  const LiveSetup({
    required this.instructions,
    this.voice = 'Achernar',
    this.languageCode = 'en-IN',
    this.resumeHandle,
  });

  /// System instruction: who Vaani is, the chart, the conversation so far.
  final String instructions;

  /// Prebuilt Gemini voice. Achernar is listed as a soft female voice.
  final String voice;

  /// Accent/voice locale; null lets the model choose. Vaani still answers in
  /// the language the person speaks.
  final String? languageCode;

  /// Continue an earlier session.
  final String? resumeHandle;

  LiveSetup withoutLanguage() =>
      LiveSetup(instructions: instructions, voice: voice, languageCode: null, resumeHandle: resumeHandle);

  LiveSetup resumingWith(String? handle) =>
      LiveSetup(instructions: instructions, voice: voice, languageCode: languageCode, resumeHandle: handle);
}

/// An open live voice session.
abstract interface class LiveLink {
  Stream<LiveEvent> get events;

  /// The model that answered.
  String get model;

  /// Microphone audio: 16-bit little-endian PCM, 16 kHz, mono.
  void sendAudio(Uint8List pcm);

  /// The microphone stopped (muted).
  void endAudio();

  /// A text message from the person (for example the call starting).
  void sendText(String text);

  Future<void> close();
}

/// Opens live sessions. Swappable for tests.
abstract interface class LiveConnector {
  /// Throws [LiveException].
  Future<LiveLink> connect(LiveSetup setup);
}

/// The Gemini Live API over a WebSocket, with the person's API key.
///
/// Tries [models] in order (the last one that worked first) and moves on
/// when a model is missing or out of free quota.
class GeminiLiveConnector implements LiveConnector {
  GeminiLiveConnector(this.apiKey, {List<String>? models, this.connectTimeout = const Duration(seconds: 12)})
    : models = models ?? defaultModels;

  final String apiKey;
  final List<String> models;
  final Duration connectTimeout;

  /// Live models, best first: the stable one, the newest, then previews.
  static const defaultModels = [
    'gemini-3.8-live',
    'gemini-4-live',
    'gemini-3.1-flash-live-preview',
    'gemini-2.5-flash-native-audio-preview-12-2025',
  ];

  static String? _lastGood;

  static const _host = 'generativelanguage.googleapis.com';
  static const _path = '/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';

  @override
  Future<LiveLink> connect(LiveSetup setup) async {
    final order = [
      ?_lastGood,
      for (final m in models)
        if (m != _lastGood) m,
    ];
    LiveException? last;
    for (final model in order) {
      try {
        final link = await _open(model, setup);
        _lastGood = model;
        return link;
      } on LiveException catch (e) {
        last = e;
        if (e.problem == LiveProblem.badKey || e.problem == LiveProblem.network) rethrow;
        if (e.detail.toLowerCase().contains('language') && setup.languageCode != null) {
          try {
            final link = await _open(model, setup.withoutLanguage());
            _lastGood = model;
            return link;
          } on LiveException catch (e2) {
            last = e2;
          }
        }
        if (_lastGood == model) _lastGood = null;
      }
    }
    throw last ?? const LiveException(LiveProblem.other, 'no model');
  }

  Future<LiveLink> _open(String model, LiveSetup setup) async {
    final uri = Uri(scheme: 'wss', host: _host, path: _path, queryParameters: {'key': apiKey});
    final WebSocketChannel channel;
    try {
      channel = WebSocketChannel.connect(uri);
      await channel.ready.timeout(connectTimeout);
    } catch (e) {
      throw LiveException(LiveProblem.network, '$e');
    }
    final events = StreamController<LiveEvent>.broadcast();
    final ready = Completer<void>();
    late final StreamSubscription<dynamic> sub;
    sub = channel.stream.listen(
      (frame) {
        final Map<String, dynamic> msg;
        try {
          final text = frame is String ? frame : utf8.decode(frame as List<int>);
          msg = jsonDecode(text) as Map<String, dynamic>;
        } catch (e) {
          debugPrint('Live: unreadable frame: $e');
          return;
        }
        if (msg.containsKey('setupComplete')) {
          if (!ready.isCompleted) ready.complete();
          return;
        }
        for (final e in GeminiLiveProtocol.parse(msg)) {
          events.add(e);
        }
      },
      onError: (Object e) {
        final ex = LiveException(LiveProblem.network, '$e');
        if (!ready.isCompleted) ready.completeError(ex);
        events.add(const LiveClosed(LiveProblem.network));
      },
      onDone: () {
        final problem = GeminiLiveProtocol.problemFor(channel.closeCode, channel.closeReason);
        if (!ready.isCompleted) {
          ready.completeError(
            LiveException(problem ?? LiveProblem.other, '${channel.closeCode} ${channel.closeReason}'),
          );
        }
        events.add(LiveClosed(problem));
        events.close();
      },
    );
    channel.sink.add(jsonEncode(GeminiLiveProtocol.setupMessage(model, setup)));
    try {
      await ready.future.timeout(connectTimeout);
    } on TimeoutException {
      await sub.cancel();
      await channel.sink.close();
      throw const LiveException(LiveProblem.network, 'setup timed out');
    } on LiveException {
      await sub.cancel();
      rethrow;
    }
    return _GeminiLiveLink(model, channel, events, sub);
  }
}

class _GeminiLiveLink implements LiveLink {
  _GeminiLiveLink(this.model, this._channel, this._events, this._sub);

  @override
  final String model;
  final WebSocketChannel _channel;
  final StreamController<LiveEvent> _events;
  final StreamSubscription<dynamic> _sub;
  bool _closed = false;

  @override
  Stream<LiveEvent> get events => _events.stream;

  void _send(Map<String, dynamic> msg) {
    if (_closed) return;
    try {
      _channel.sink.add(jsonEncode(msg));
    } catch (e) {
      debugPrint('Live send failed: $e');
    }
  }

  @override
  void sendAudio(Uint8List pcm) => _send(GeminiLiveProtocol.audioMessage(pcm));

  @override
  void endAudio() => _send(const {
    'realtimeInput': {'audioStreamEnd': true},
  });

  @override
  void sendText(String text) => _send({
    'realtimeInput': {'text': text},
  });

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _sub.cancel();
    await _channel.sink.close();
    if (!_events.isClosed) await _events.close();
  }
}

/// The Gemini Live JSON messages (kept pure for tests).
abstract final class GeminiLiveProtocol {
  static Map<String, dynamic> setupMessage(String model, LiveSetup s) {
    // Legacy 2.5 native-audio models pick the language themselves and
    // reject a language code.
    final language = model.contains('2.5') ? null : s.languageCode;
    return {
      'setup': {
        'model': 'models/$model',
        'generationConfig': {
          'responseModalities': ['AUDIO'],
          'speechConfig': {
            'voiceConfig': {
              'prebuiltVoiceConfig': {'voiceName': s.voice},
            },
            'languageCode': ?language,
          },
        },
        'systemInstruction': {
          'parts': [
            {'text': s.instructions},
          ],
        },
        'inputAudioTranscription': <String, dynamic>{},
        'outputAudioTranscription': <String, dynamic>{},
        'sessionResumption': s.resumeHandle == null ? <String, dynamic>{} : {'handle': s.resumeHandle},
        'contextWindowCompression': {'slidingWindow': <String, dynamic>{}},
      },
    };
  }

  static Map<String, dynamic> audioMessage(Uint8List pcm) => {
    'realtimeInput': {
      'audio': {'data': base64Encode(pcm), 'mimeType': 'audio/pcm;rate=16000'},
    },
  };

  /// Events in one server message, in the order to handle them.
  static List<LiveEvent> parse(Map<String, dynamic> msg) {
    final out = <LiveEvent>[];
    final sc = msg['serverContent'];
    if (sc is Map) {
      if (sc['interrupted'] == true) out.add(const LiveInterrupted());
      final heard = _text(sc['inputTranscription']);
      if (heard.isNotEmpty) out.add(LiveHeard(heard));
      final turn = sc['modelTurn'];
      if (turn is Map && turn['parts'] is List) {
        for (final part in turn['parts'] as List) {
          final data = part is Map ? part['inlineData'] : null;
          if (data is Map && data['data'] is String) {
            final mime = (data['mimeType'] as String?) ?? 'audio/pcm';
            if (mime.startsWith('audio/')) {
              try {
                out.add(LiveAudio(base64Decode(data['data'] as String)));
              } catch (_) {}
            }
          }
        }
      }
      final said = _text(sc['outputTranscription']);
      if (said.isNotEmpty) out.add(LiveSaid(said));
      if (sc['turnComplete'] == true) out.add(const LiveTurnDone());
    }
    if (msg['goAway'] is Map) out.add(const LiveGoAway());
    final resume = msg['sessionResumptionUpdate'];
    if (resume is Map && resume['resumable'] == true) {
      final h = resume['newHandle'];
      if (h is String && h.isNotEmpty) out.add(LiveResume(h));
    }
    return out;
  }

  static String _text(Object? t) => t is Map && t['text'] is String ? t['text'] as String : '';

  /// The problem behind a closed connection; null for a normal close.
  static LiveProblem? problemFor(int? code, String? reason) {
    final r = (reason ?? '').toLowerCase();
    if (r.contains('api key') ||
        r.contains('api_key') ||
        r.contains('permission denied') ||
        r.contains('unauthenticated')) {
      return LiveProblem.badKey;
    }
    if (r.contains('quota') || r.contains('exhausted') || r.contains('rate limit') || r.contains('429')) {
      return LiveProblem.quota;
    }
    if (r.contains('not found') ||
        r.contains('not supported') ||
        r.contains('model') ||
        r.contains('voice') ||
        r.contains('invalid argument') ||
        r.contains('language')) {
      return LiveProblem.model;
    }
    if (code == null || code == 1000 || code == 1001) return null;
    return LiveProblem.other;
  }
}
