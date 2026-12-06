import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/services/call/live_link.dart';

void main() {
  group('GeminiLiveProtocol.setupMessage', () {
    const setup = LiveSetup(instructions: 'You are Vaani.');

    test('asks for audio in Vaani\'s voice, with transcripts and resumption', () {
      final m = GeminiLiveProtocol.setupMessage('gemini-3.1-flash-live-preview', setup)['setup'] as Map;
      expect(m['model'], 'models/gemini-3.1-flash-live-preview');
      final gen = m['generationConfig'] as Map;
      expect(gen['responseModalities'], ['AUDIO']);
      final speech = gen['speechConfig'] as Map;
      expect(speech['voiceConfig'], {
        'prebuiltVoiceConfig': {'voiceName': 'Achernar'},
      });
      expect(speech['languageCode'], 'en-IN');
      expect(m['systemInstruction'], {
        'parts': [
          {'text': 'You are Vaani.'},
        ],
      });
      expect(m['inputAudioTranscription'], isEmpty);
      expect(m['outputAudioTranscription'], isEmpty);
      expect(m['sessionResumption'], isEmpty);
      expect(m.containsKey('contextWindowCompression'), isTrue);
      // Plain JSON.
      expect(() => jsonEncode(m), returnsNormally);
    });

    test('2.5 native-audio models choose the language themselves', () {
      final m = GeminiLiveProtocol.setupMessage('gemini-2.5-flash-native-audio-preview-12-2025', setup)['setup'] as Map;
      final speech = (m['generationConfig'] as Map)['speechConfig'] as Map;
      expect(speech.containsKey('languageCode'), isFalse);
    });

    test('without a language and when resuming', () {
      final s = setup.withoutLanguage().resumingWith('h-42');
      final m = GeminiLiveProtocol.setupMessage('gemini-4-live', s)['setup'] as Map;
      final speech = (m['generationConfig'] as Map)['speechConfig'] as Map;
      expect(speech.containsKey('languageCode'), isFalse);
      expect(m['sessionResumption'], {'handle': 'h-42'});
    });
  });

  test('audio goes as base64 16 kHz PCM', () {
    final m = GeminiLiveProtocol.audioMessage(Uint8List.fromList([1, 2, 3, 4]));
    expect(m, {
      'realtimeInput': {
        'audio': {
          'data': base64Encode([1, 2, 3, 4]),
          'mimeType': 'audio/pcm;rate=16000',
        },
      },
    });
  });

  group('GeminiLiveProtocol.parse', () {
    test('a server message becomes events in order', () {
      final events = GeminiLiveProtocol.parse({
        'serverContent': {
          'inputTranscription': {'text': 'When will I marry?'},
          'modelTurn': {
            'parts': [
              {
                'inlineData': {
                  'mimeType': 'audio/pcm;rate=24000',
                  'data': base64Encode([9, 8, 7, 6]),
                },
              },
              {'text': 'ignored thought'},
            ],
          },
          'outputTranscription': {'text': 'Jupiter helps in 2027.'},
          'turnComplete': true,
        },
      });
      expect(events.map((e) => e.runtimeType), [LiveHeard, LiveAudio, LiveSaid, LiveTurnDone]);
      expect((events[0] as LiveHeard).text, 'When will I marry?');
      expect((events[1] as LiveAudio).pcm, [9, 8, 7, 6]);
      expect((events[2] as LiveSaid).text, 'Jupiter helps in 2027.');
    });

    test('interrupted comes first, so old audio is dropped before anything new', () {
      final events = GeminiLiveProtocol.parse({
        'serverContent': {
          'interrupted': true,
          'inputTranscription': {'text': 'wait'},
        },
      });
      expect(events.map((e) => e.runtimeType), [LiveInterrupted, LiveHeard]);
    });

    test('go away and resumption handles', () {
      expect(
        GeminiLiveProtocol.parse({
          'goAway': {'timeLeft': '10s'},
        }).single,
        isA<LiveGoAway>(),
      );
      final resume = GeminiLiveProtocol.parse({
        'sessionResumptionUpdate': {'newHandle': 'abc', 'resumable': true},
      });
      expect((resume.single as LiveResume).handle, 'abc');
      expect(
        GeminiLiveProtocol.parse({
          'sessionResumptionUpdate': {'newHandle': 'abc', 'resumable': false},
        }),
        isEmpty,
      );
    });

    test('unknown or broken content is ignored', () {
      expect(GeminiLiveProtocol.parse({'usageMetadata': {}}), isEmpty);
      expect(
        GeminiLiveProtocol.parse({
          'serverContent': {
            'modelTurn': {
              'parts': [
                {
                  'inlineData': {'mimeType': 'audio/pcm', 'data': '***not base64***'},
                },
                {
                  'inlineData': {
                    'mimeType': 'image/png',
                    'data': base64Encode([1]),
                  },
                },
              ],
            },
          },
        }),
        isEmpty,
      );
    });
  });

  test('close reasons are explained', () {
    expect(GeminiLiveProtocol.problemFor(1007, 'API key not valid. Please pass a valid API key.'), LiveProblem.badKey);
    expect(GeminiLiveProtocol.problemFor(1011, 'You exceeded your current quota'), LiveProblem.quota);
    expect(GeminiLiveProtocol.problemFor(1011, 'Resource has been exhausted'), LiveProblem.quota);
    expect(
      GeminiLiveProtocol.problemFor(1008, 'models/gemini-x is not found for API version v1beta'),
      LiveProblem.model,
    );
    expect(GeminiLiveProtocol.problemFor(1000, ''), isNull);
    expect(GeminiLiveProtocol.problemFor(null, null), isNull);
    expect(GeminiLiveProtocol.problemFor(1011, 'Internal error'), LiveProblem.other);
  });
}
