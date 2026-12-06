import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/services/call/call_voice.dart';

void main() {
  group('pickWomansVoice', () {
    test('iOS: a female voice for the language, enhanced first', () {
      final pick = pickWomansVoice([
        {'name': 'Rishi', 'locale': 'en-IN', 'gender': 'male'},
        {'name': 'Veena', 'locale': 'en-IN', 'gender': 'female', 'quality': 'default'},
        {'name': 'Isha', 'locale': 'en-IN', 'gender': 'female', 'quality': 'enhanced'},
        {'name': 'Samantha', 'locale': 'en-US', 'gender': 'female', 'quality': 'enhanced'},
      ], 'en-IN');
      expect(pick, {'name': 'Isha', 'locale': 'en-IN'});
    });

    test('Samsung voices: SMTf is female, SMTm is male', () {
      final pick = pickWomansVoice([
        {'name': 'hin-ind-SMTm00', 'locale': 'hi_IN'},
        {'name': 'hin-ind-SMTf00', 'locale': 'hi_IN'},
      ], 'hi-IN');
      expect(pick?['name'], 'hin-ind-SMTf00');
    });

    test('names that say male are never picked', () {
      expect(
        pickWomansVoice([
          {'name': 'bn-IN-male-1', 'locale': 'bn-IN'},
        ], 'bn-IN'),
        isNull,
      );
    });

    test('unknown genders leave the default voice', () {
      expect(
        pickWomansVoice([
          {'name': 'hi-in-x-hia-local', 'locale': 'hi-IN'},
          {'name': 'hi-in-x-hid-network', 'locale': 'hi-IN'},
        ], 'hi-IN'),
        isNull,
      );
    });
  });
}
