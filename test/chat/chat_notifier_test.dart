import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/data/chat_providers.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/services/ai_service.dart';
import 'package:hive_ce/hive_ce.dart';

import '../support/test_profile.dart';

class FakeBackend implements AstrologerBackend {
  FakeBackend(this.behaviour);

  /// Called for each question (0, 1, ...); returns the streamed answers.
  Stream<String> Function(int call) behaviour;
  final contexts = <String>[];
  final histories = <List<ChatTurn>>[];
  final questions = <String>[];

  @override
  Stream<String> reply({
    required String chartContext,
    required List<ChatTurn> history,
    required String question,
  }) {
    contexts.add(chartContext);
    histories.add(history);
    questions.add(question);
    return behaviour(questions.length - 1);
  }
}

/// Streams [text] in two events; each event is the whole answer so far.
Stream<String> _answer(String text) async* {
  yield text.substring(0, text.length ~/ 2);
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
    dir = await Directory.systemTemp.createTemp('grahavani_chat');
    store = await LocalStore.openAt(dir.path);
    await store.saveProfile(testProfile());
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  ProviderContainer container(AstrologerBackend? backend) {
    final c = ProviderContainer(overrides: [
      localStoreProvider.overrideWithValue(store),
      astrologerBackendProvider.overrideWithValue(backend),
      ephemerisProvider.overrideWith((ref) async => eph),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('asking streams the answer, sends the chart and saves the chat', () async {
    final backend = FakeBackend((_) => _answer('Your 10th house is strong.'));
    final c = container(backend);
    final seen = <String?>[];
    c.listen(chatProvider.select((s) => s.pending), (_, p) => seen.add(p));

    await c.read(chatProvider.notifier).send('  How is my career?  ');
    final s = c.read(chatProvider);

    expect(s.messages.map((m) => m.fromUser), [true, false]);
    expect(s.messages.first.text, 'How is my career?');
    expect(s.messages.last.text, 'Your 10th house is strong.');
    expect(s.busy, isFalse);
    expect(s.error, isNull);
    expect(seen, ['', 'Your 10th hou', 'Your 10th house is strong.', null]);

    expect(backend.questions.single, 'How is my career?');
    expect(backend.histories.single, isEmpty);
    // The AI gets the calculated chart.
    expect(backend.contexts.single, contains('Lagna: Virgo'));
    expect(backend.contexts.single, contains('Jyeshtha'));
    expect(backend.contexts.single, contains('VIMSHOTTARI DASHA'));

    expect(store.loadChat('p1').length, 2);
  });

  test('earlier turns are passed as history, not the new question', () async {
    final backend = FakeBackend((i) => _answer('Answer number ${i + 1}.'));
    final c = container(backend);
    final n = c.read(chatProvider.notifier);
    await n.send('first');
    await n.send('second');
    expect(backend.histories[1].map((t) => t.text), ['first', 'Answer number 1.']);
    expect(backend.questions, ['first', 'second']);
  });

  test('an error keeps the question and retry answers it', () async {
    final backend = FakeBackend((i) => i == 0
        ? Stream.error(const AstrologerException(AstrologerMessages.offline))
        : _answer('Back online.'));
    final c = container(backend);
    final n = c.read(chatProvider.notifier);

    await n.send('Will I travel?');
    var s = c.read(chatProvider);
    expect(s.error?.message, AstrologerMessages.offline);
    expect(s.busy, isFalse);
    expect(s.messages.length, 1);
    expect(s.messages.single.fromUser, isTrue);

    await n.retry();
    s = c.read(chatProvider);
    expect(s.error, isNull);
    expect(s.messages.map((m) => m.text), ['Will I travel?', 'Back online.']);
    expect(backend.questions, ['Will I travel?', 'Will I travel?']);
  });

  test('an unexpected error becomes the general friendly message', () async {
    final c = container(FakeBackend((_) => Stream.error(StateError('boom'))));
    await c.read(chatProvider.notifier).send('Hello');
    expect(c.read(chatProvider).error?.message, AstrologerMessages.general);
  });

  test('without an API key the chat asks for one', () async {
    final c = container(null);
    await c.read(chatProvider.notifier).send('Hello');
    final e = c.read(chatProvider).error!;
    expect(e.badKey, isTrue);
    expect(e.message, contains('API key'));
  });

  test('an empty answer is replaced by a polite fallback text', () async {
    final c = container(FakeBackend((_) => Stream.value('   ')));
    await c.read(chatProvider.notifier).send('Hello');
    expect(c.read(chatProvider).messages.last.text, contains('could not find an answer'));
  });

  test('blank questions are ignored', () async {
    final backend = FakeBackend((_) => _answer('x'));
    final c = container(backend);
    await c.read(chatProvider.notifier).send('   ');
    expect(backend.questions, isEmpty);
    expect(c.read(chatProvider).messages, isEmpty);
  });

  test('the conversation is restored after a restart; clear removes it', () async {
    final c1 = container(FakeBackend((_) => _answer('Remember me.')));
    await c1.read(chatProvider.notifier).send('Do you remember?');

    final c2 = container(FakeBackend((_) => _answer('unused')));
    expect(c2.read(chatProvider).messages.map((m) => m.text),
        ['Do you remember?', 'Remember me.']);

    await c2.read(chatProvider.notifier).clear();
    expect(c2.read(chatProvider).messages, isEmpty);
    expect(store.loadChat('p1'), isEmpty);
  });

  test('deleting a profile also deletes its chat', () async {
    final c = container(FakeBackend((_) => _answer('Hello there.')));
    await c.read(chatProvider.notifier).send('Hi');
    expect(store.loadChat('p1'), isNotEmpty);
    await c.read(profilesProvider.notifier).delete('p1');
    expect(store.loadChat('p1'), isEmpty);
  });
}
