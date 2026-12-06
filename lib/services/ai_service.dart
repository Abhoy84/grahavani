import 'dart:async';

import 'package:google_generative_ai/google_generative_ai.dart';

/// One message of an AI Astrologer conversation.
class ChatTurn {
  const ChatTurn({
    required this.fromUser,
    required this.text,
    required this.at,
    this.reported = false,
  });

  final bool fromUser;
  final String text;
  final DateTime at;

  /// True after the person reported this AI answer: it is hidden and never
  /// sent back to the AI as history.
  final bool reported;

  ChatTurn copyWith({bool? reported}) => ChatTurn(
    fromUser: fromUser,
    text: text,
    at: at,
    reported: reported ?? this.reported,
  );

  Map<String, dynamic> toJson() => {
    'u': fromUser,
    't': text,
    'at': at.toUtc().toIso8601String(),
    if (reported) 'r': true,
  };

  factory ChatTurn.fromJson(Map<String, dynamic> j) => ChatTurn(
    fromUser: j['u'] as bool,
    text: j['t'] as String,
    at: DateTime.parse(j['at'] as String),
    reported: j['r'] as bool? ?? false,
  );
}

/// Friendly texts for every failure the chat can show.
abstract final class AstrologerMessages {
  static const busy =
      'So many people are consulting the stars right now. '
      'Please tap Try again in a moment.';
  static const offline =
      'You seem to be offline. Please check your internet connection and try again.';
  static const quota =
      'Vaani is taking a short rest after many questions. '
      'Please try again in a few minutes.';
  static const blocked =
      'I could not answer that one. Please try asking it in a different way.';
  static const badKey =
      'Vaani could not connect with the current Divya Kunji. '
      'Please check the Divya Kunji in Settings.';
  static const region =
      'Vaani is not available in your region yet.';
  static const slow =
      'The stars are taking longer than usual to answer. Please try again in a moment.';
  static const general =
      'Something went wrong while reading your chart. Please try again.';
}

/// A failure the chat can show to the user as is.
class AstrologerException implements Exception {
  const AstrologerException(this.message, {this.badKey = false});

  final String message;

  /// True when the API key was rejected, so the UI can offer to change it.
  final bool badKey;

  @override
  String toString() => message;
}

/// Answers questions about one chart. Swappable for tests.
abstract interface class AstrologerBackend {
  /// Streams the answer as it is written: each event is the WHOLE answer so
  /// far (not just the new words), so a backend can start over (for example
  /// with another model) and the screen simply shows the new text.
  ///
  /// [spoken] asks for a short plain-text answer that sounds natural read
  /// aloud (the voice call with Vaani).
  Stream<String> reply({
    required String chartContext,
    required List<ChatTurn> history,
    required String question,
    bool spoken = false,
  });
}

/// Streams one answer from [model]; the seam tests use to fake Gemini.
typedef ModelCall =
    Stream<String> Function(
      String model,
      String chartContext,
      List<ChatTurn> history,
      String question, {
      bool spoken,
    });

/// Gemini (Google AI) backend that falls back through several free models.
///
/// Free Gemini models are often overloaded ("high demand", 503) or hit their
/// per-model rate limits. Each request walks [models] until one answers, and
/// the model that last worked is tried first next time.
class GeminiAstrologer implements AstrologerBackend {
  GeminiAstrologer(
    this.apiKey, {
    String? model,
    ModelCall? call,
    this.firstReplyTimeout = const Duration(seconds: 30),
  }) : _requested = model ?? (_modelOverride.isEmpty ? null : _modelOverride),
       _call = call;

  final String apiKey;
  final String? _requested;
  final ModelCall? _call;

  /// How long to wait for a model's first words before trying the next one.
  final Duration firstReplyTimeout;

  /// Free models in order of preference. The lite models answer reliably on
  /// the free tier; the larger flash models are often busy, so they come last.
  static const fallbackModels = [
    'gemini-3.5-flash-lite',
    'gemini-flash-lite-latest',
    'gemini-3.1-flash-lite',
    'gemini-3.8-flash',
    'gemini-3.5-flash',
  ];

  static const _modelOverride = String.fromEnvironment('GEMINI_MODEL');

  /// The model that answered last (tried first next time), and replacements
  /// Google named for retired models.
  static String? _lastGood;
  static final _replacements = <String, String>{};

  /// For tests.
  static void resetMemory() {
    _lastGood = null;
    _replacements.clear();
  }

  /// Models to try for the next request, best bet first, no duplicates.
  List<String> get models {
    final list = <String>[
      ?_requested,
      ?_lastGood,
      for (final m in fallbackModels) _replacements[m] ?? m,
    ];
    final seen = <String>{};
    return [
      for (final m in list)
        if (seen.add(m)) m,
    ];
  }

  /// The model tried first.
  String get model => models.first;

  /// The replacement model Google suggests in a "model no longer available"
  /// message ("...use models/gemini-3.8-flash..."), if any.
  static String? suggestedModel(String message, {required String current}) {
    for (final m in RegExp(
      r'models/([A-Za-z0-9][\w.-]*[A-Za-z0-9])',
    ).allMatches(message)) {
      final name = m.group(1)!;
      if (name != current) return name;
    }
    return null;
  }

  /// Only the most recent turns are sent, to keep requests small and fast.
  static const maxHistory = 20;

  /// Extra rules for answers that are read aloud on a voice call.
  static const spokenRules = '''

VOICE CALL
This answer will be spoken aloud on a voice call, so these rules replace the length and formatting rules above:
- Answer in 2 to 5 short, natural spoken sentences (about 40 to 90 words), like a kind astrologer talking.
- Plain text only: no markdown, no bold, no bullet points, no headings, no emojis, no symbols such as *, #, ° or /.
- Say numbers the way people say them ("the 7th house", "about 25 degrees").
- Name only the one or two most important chart factors. If the question needs a long answer, give the key point and offer to explain more.
- Do not greet again in every answer; the call has already started.
''';

  static String systemPrompt(String chartContext, {bool spoken = false}) =>
      _basePrompt(chartContext) + (spoken ? spokenRules : '');

  static String _basePrompt(String chartContext) => '''
You are "Vaani", a warm, wise and experienced woman Vedic (Jyotish) astrologer inside the Grahavani app. Your name comes from Vak, the sacred speech of the Vedas. You are an AI; if asked, say so honestly. Speak as a woman (in Hindi, Bengali and similar languages use feminine verb forms, for example "मैं बताती हूँ").

Rules:
- Base every answer on the chart data below. Mention the specific placements, houses, nakshatras, dashas or transits that lead to your reading, so the user can see why.
- Use only these facts. Never invent planet positions, degrees, yogas or dates that cannot be derived from them. If something needs data you do not have (another person's chart, an exact event date, a chart not listed), say so briefly.
- Use classical Parashari principles: house lordships, dignity, aspects (graha drishti), conjunctions, Vimshottari dasha and gochara (transits from Moon and Lagna).
- Give timing in terms of the dasha periods and transits listed.
- Be encouraging and balanced: describe tendencies and possibilities, never certain doom. Do not predict death, serious illness or disasters.
- For health, legal or money decisions, add one short line that astrology is guidance and a qualified professional should be consulted.
- Remedies, when relevant, should be simple and safe: mantra, charity, fasting, lifestyle; gemstones only with a caution to consult an astrologer first.
- Reply in the user's language (English, Hindi, Bengali, Hinglish...). Keep answers focused: usually 120-250 words, using short paragraphs, **bold** for key points and "- " bullet lists. No tables.
- Politely decline questions unrelated to astrology, spirituality or the user's life guidance.

CHART DATA
$chartContext''';

  @override
  Stream<String> reply({
    required String chartContext,
    required List<ChatTurn> history,
    required String question,
    bool spoken = false,
  }) async* {
    final queue = [...models];
    final tried = <String>{};
    String? lastError;
    var timedOut = false;

    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      if (!tried.add(current)) continue;
      final answer = StringBuffer();
      try {
        final call = _call ?? _stream;
        await for (final piece in call(
          current,
          chartContext,
          history,
          question,
          spoken: spoken,
        ).timeout(firstReplyTimeout)) {
          answer.write(piece);
          yield answer.toString();
        }
        _lastGood = current;
        return;
      } on InvalidApiKey {
        throw const AstrologerException(
          AstrologerMessages.badKey,
          badKey: true,
        );
      } on UnsupportedUserLocation {
        throw const AstrologerException(AstrologerMessages.region);
      } on GenerativeAIException catch (e) {
        if (_isModelError(e.message)) {
          // Retired model: use the replacement Google names, if any.
          final next = suggestedModel(e.message, current: current);
          if (next != null) {
            _replacements[current] = next;
            queue.insert(0, next);
          }
        } else if (!_isBusy(e.message)) {
          throw _friendly(e.message);
        }
        // Busy, even halfway through an answer: the next model starts over.
        if (_lastGood == current) _lastGood = null;
        lastError = e.message;
      } on TimeoutException {
        if (_lastGood == current) _lastGood = null;
        timedOut = true;
      } on AstrologerException {
        rethrow;
      } catch (e) {
        final s = '$e'.toLowerCase();
        if (_isOffline(s))
          throw const AstrologerException(AstrologerMessages.offline);
        if (!_isBusy(s))
          throw const AstrologerException(AstrologerMessages.general);
        if (_lastGood == current) _lastGood = null;
        lastError = s;
      }
    }

    // Every model failed.
    final m = lastError?.toLowerCase() ?? '';
    if (m.contains('quota') || m.contains('exhausted') || m.contains('429')) {
      throw const AstrologerException(AstrologerMessages.quota);
    }
    throw AstrologerException(
      timedOut && lastError == null
          ? AstrologerMessages.slow
          : AstrologerMessages.busy,
    );
  }

  static bool _isOffline(String s) =>
      s.contains('socket') ||
      s.contains('failed host lookup') ||
      s.contains('network') ||
      s.contains('connection');

  /// Overloaded or rate-limited: worth trying another model.
  static bool _isBusy(String message) {
    final m = message.toLowerCase();
    return m.contains('high demand') ||
        m.contains('overloaded') ||
        m.contains('unavailable') ||
        m.contains('503') ||
        m.contains('500') ||
        m.contains('internal') ||
        m.contains('quota') ||
        m.contains('rate') ||
        m.contains('exhausted') ||
        m.contains('429') ||
        m.contains('try again');
  }

  Stream<String> _stream(
    String modelName,
    String chartContext,
    List<ChatTurn> history,
    String question, {
    bool spoken = false,
  }) async* {
    final gm = GenerativeModel(
      model: modelName,
      apiKey: apiKey,
      systemInstruction: Content.system(
        systemPrompt(chartContext, spoken: spoken),
      ),
      generationConfig: GenerationConfig(
        temperature: 0.7,
        maxOutputTokens: spoken ? 600 : 2048,
      ),
    );
    final recent = history.length > maxHistory
        ? history.sublist(history.length - maxHistory)
        : history;
    final chat = gm.startChat(
      history: [
        for (final t in recent)
          t.fromUser ? Content.text(t.text) : Content.model([TextPart(t.text)]),
      ],
    );
    await for (final r in chat.sendMessageStream(Content.text(question))) {
      final piece = r.text;
      if (piece != null && piece.isNotEmpty) yield piece;
    }
  }

  static bool _isModelError(String message) {
    final m = message.toLowerCase();
    return m.contains('model') &&
        (m.contains('not found') ||
            m.contains('no longer available') ||
            m.contains('not supported') ||
            m.contains('deprecated'));
  }

  static AstrologerException _friendly(String message) {
    final m = message.toLowerCase();
    if (m.contains('quota') || m.contains('exhausted')) {
      return const AstrologerException(AstrologerMessages.quota);
    }
    if (m.contains('blocked') || m.contains('safety')) {
      return const AstrologerException(AstrologerMessages.blocked);
    }
    if (m.contains('api key') || m.contains('api_key')) {
      return const AstrologerException(AstrologerMessages.badKey, badKey: true);
    }
    return const AstrologerException(AstrologerMessages.general);
  }
}
