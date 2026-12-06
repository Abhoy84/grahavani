import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:grahavani/services/ai_service.dart';

Stream<String> _ok(List<String> pieces) async* {
  for (final p in pieces) {
    yield p;
  }
}

Stream<String> _fail(Object e, {List<String> before = const []}) async* {
  for (final p in before) {
    yield p;
  }
  throw e;
}

void main() {
  setUp(GeminiAstrologer.resetMemory);
  tearDown(GeminiAstrologer.resetMemory);

  /// Runs one request; each call to a model uses the next behaviour (the last
  /// one repeats).
  Future<({List<String> events, List<String> tried, Object? error})> run(
    List<Stream<String> Function(String model)> behaviours, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final tried = <String>[];
    final ai = GeminiAstrologer(
      'test-key',
      firstReplyTimeout: timeout,
      call: (model, ctx, history, q, {spoken = false}) {
        tried.add(model);
        final i = tried.length - 1;
        return (i < behaviours.length ? behaviours[i] : behaviours.last)(model);
      },
    );
    final events = <String>[];
    Object? error;
    try {
      await for (final e in ai.reply(chartContext: 'ctx', history: const [], question: 'q')) {
        events.add(e);
      }
    } catch (e) {
      error = e;
    }
    return (events: events, tried: tried, error: error);
  }

  GenerativeAIException busy() =>
      GenerativeAIException('This model is currently experiencing high demand (503)');

  test('streams the WHOLE answer so far and remembers the model that worked', () async {
    final r = await run([(_) => _ok(['Namaste. ', 'Your Moon is strong.'])]);
    expect(r.error, isNull);
    expect(r.events, ['Namaste. ', 'Namaste. Your Moon is strong.']);
    expect(r.tried, [GeminiAstrologer.fallbackModels.first]);
    expect(GeminiAstrologer('k').model, GeminiAstrologer.fallbackModels.first);
  });

  test('a busy model falls through to the next, which is then tried first next time', () async {
    final r = await run([(_) => _fail(busy()), (_) => _ok(['Done'])]);
    expect(r.error, isNull);
    expect(r.events.last, 'Done');
    expect(r.tried, GeminiAstrologer.fallbackModels.take(2));
    expect(GeminiAstrologer('k').model, GeminiAstrologer.fallbackModels[1]);
  });

  test('a model that breaks halfway makes the next one start over', () async {
    final r = await run([
      (_) => _fail(busy(), before: ['Half an ans']),
      (_) => _ok(['Full answer']),
    ]);
    expect(r.events, ['Half an ans', 'Full answer']);
  });

  test('a retired model is replaced by the one Google names', () async {
    final r = await run([
      (m) => _fail(GenerativeAIException(
          'models/$m is no longer available. Please use models/gemini-9-flash instead.')),
      (_) => _ok(['Hello']),
    ]);
    expect(r.error, isNull);
    expect(r.tried, [GeminiAstrologer.fallbackModels.first, 'gemini-9-flash']);
    // The replacement now stands in for the retired model.
    final next = GeminiAstrologer('k').models;
    expect(next.first, 'gemini-9-flash');
    expect(next, isNot(contains(GeminiAstrologer.fallbackModels.first)));
  });

  test('suggestedModel picks the named replacement, ignoring the current model', () {
    expect(
      GeminiAstrologer.suggestedModel('models/old-one is gone, use models/new-one-2.5.',
          current: 'old-one'),
      'new-one-2.5',
    );
    expect(GeminiAstrologer.suggestedModel('nothing useful here', current: 'x'), isNull);
    expect(GeminiAstrologer.suggestedModel('models/x only', current: 'x'), isNull);
  });

  test('every model busy gives the busy message; quota wording gives the quota message', () async {
    var r = await run([(_) => _fail(busy())]);
    expect(r.tried.length, GeminiAstrologer.fallbackModels.length);
    expect((r.error as AstrologerException).message, AstrologerMessages.busy);

    GeminiAstrologer.resetMemory();
    r = await run([(_) => _fail(GenerativeAIException('429 You exceeded your current quota'))]);
    expect((r.error as AstrologerException).message, AstrologerMessages.quota);
  });

  test('a non-busy error stops at once with a friendly message', () async {
    final r = await run(
        [(_) => _fail(GenerativeAIException('Response was blocked due to safety'))]);
    expect(r.tried.length, 1);
    expect((r.error as AstrologerException).message, AstrologerMessages.blocked);
  });

  test('a rejected key asks the user to check the key', () async {
    final r = await run([(_) => _fail(InvalidApiKey('API key not valid'))]);
    final e = r.error as AstrologerException;
    expect(e.badKey, isTrue);
    expect(e.message, AstrologerMessages.badKey);
    expect(r.tried.length, 1);
  });

  test('offline is reported as offline, not as a busy server', () async {
    final r = await run([(_) => _fail(Exception('SocketException: Failed host lookup'))]);
    expect((r.error as AstrologerException).message, AstrologerMessages.offline);
    expect(r.tried.length, 1);
  });

  test('a model that never answers times out and the next one is tried', () async {
    final never = StreamController<String>();
    addTearDown(never.close);
    final r = await run(
      [(_) => never.stream, (_) => _ok(['Finally'])],
      timeout: const Duration(milliseconds: 80),
    );
    expect(r.error, isNull);
    expect(r.events.last, 'Finally');
    expect(r.tried.length, 2);
  });

  test('all models time out: the "taking longer" message', () async {
    final never = StreamController<String>.broadcast();
    addTearDown(never.close);
    final r = await run([(_) => never.stream], timeout: const Duration(milliseconds: 40));
    expect((r.error as AstrologerException).message, AstrologerMessages.slow);
  });

  test('a requested model is tried first and there are no duplicates', () {
    final ai = GeminiAstrologer('k', model: GeminiAstrologer.fallbackModels[2]);
    expect(ai.model, GeminiAstrologer.fallbackModels[2]);
    expect(ai.models.toSet().length, ai.models.length);
    expect(ai.models.length, GeminiAstrologer.fallbackModels.length);
  });

  test('system prompt carries the chart and the safety rules', () {
    final p = GeminiAstrologer.systemPrompt('LAGNA: Virgo');
    expect(p, endsWith('LAGNA: Virgo'));
    expect(p, contains('Never invent planet positions'));
    expect(p, contains('Do not predict death'));
  });

  test('a voice-call answer asks for short plain spoken text', () async {
    final p = GeminiAstrologer.systemPrompt('LAGNA: Virgo', spoken: true);
    expect(p, contains('LAGNA: Virgo'));
    expect(p, contains('VOICE CALL'));
    expect(p, contains('no markdown'));
    expect(GeminiAstrologer.systemPrompt('LAGNA: Virgo'), isNot(contains('VOICE CALL')));

    final seen = <bool>[];
    final ai = GeminiAstrologer('test-key', call: (model, ctx, history, q, {spoken = false}) {
      seen.add(spoken);
      return Stream.value('ok');
    });
    await ai.reply(chartContext: 'c', history: const [], question: 'q', spoken: true).drain<void>();
    await ai.reply(chartContext: 'c', history: const [], question: 'q').drain<void>();
    expect(seen, [true, false]);
  });

  test('the reported flag survives JSON and is omitted when false', () {
    final plain = ChatTurn(fromUser: false, text: 'Answer', at: DateTime.utc(2026, 11, 27));
    expect(plain.toJson().containsKey('r'), isFalse);
    expect(ChatTurn.fromJson(plain.toJson()).reported, isFalse);
    final reported = plain.copyWith(reported: true);
    expect(reported.toJson()['r'], isTrue);
    expect(ChatTurn.fromJson(reported.toJson()).reported, isTrue);
    // Chats saved before this feature existed have no flag.
    expect(ChatTurn.fromJson({'u': false, 't': 'Old', 'at': '2026-01-01T00:00:00.000Z'}).reported, isFalse);
  });

  test('chat turns survive a JSON round trip', () {
    final t = ChatTurn(fromUser: true, text: 'Hi', at: DateTime.utc(2026, 11, 27, 10));
    final back = ChatTurn.fromJson(t.toJson());
    expect(back.fromUser, isTrue);
    expect(back.text, 'Hi');
    expect(back.at, t.at);
  });
}
