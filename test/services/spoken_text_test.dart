import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/services/call/spoken_text.dart';

void main() {
  group('SpokenText.clean', () {
    test('removes markdown marks, bullets and headings', () {
      const md = '''
## Career
Your **10th house** is _strong_.
- Saturn gives patience
* Jupiter brings [growth](https://x.y)
1. Start in 2027
''';
      expect(
        SpokenText.clean(md),
        'Career. Your 10th house is strong. Saturn gives patience. '
        'Jupiter brings growth. Start in 2027.',
      );
    });

    test('reads symbols in words and drops emojis', () {
      expect(SpokenText.clean('Moon at 25° in Taurus ✨🙏'), 'Moon at 25 degrees in Taurus.');
      expect(SpokenText.clean('career/money'), 'career or money.');
    });

    test('keeps Hindi and Bengali text', () {
      expect(SpokenText.clean('**गुरु** मजबूत है।'), 'गुरु मजबूत है।');
      expect(SpokenText.clean('বৃহস্পতি শক্তিশালী।'), 'বৃহস্পতি শক্তিশালী।');
    });
  });

  group('SpokenText.language', () {
    test('picks the voice from the script', () {
      expect(SpokenText.language('Your Jupiter is strong.'), 'en-IN');
      expect(SpokenText.language('आपका गुरु मजबूत है।'), 'hi-IN');
      expect(SpokenText.language('আপনার বৃহস্পতি শক্তিশালী।'), 'bn-IN');
      // Mostly English with one Hindi word stays English.
      expect(SpokenText.language('Your Guru (गुरु) dasha is running now.'), 'en-IN');
    });
  });

  group('SentenceFeeder', () {
    test('gives each finished sentence once while the answer grows', () {
      final f = SentenceFeeder();
      expect(f.feed('Jupiter is str'), isEmpty);
      expect(f.feed('Jupiter is strong. Mar'), ['Jupiter is strong.']);
      expect(f.feed('Jupiter is strong. Marriage looks likely in 2.5 ye'), isEmpty,
          reason: 'a decimal point is not a sentence end');
      expect(f.feed('Jupiter is strong. Marriage looks likely in 2.5 years! Be patient'),
          ['Marriage looks likely in 2.5 years!']);
      expect(f.finish('Jupiter is strong. Marriage looks likely in 2.5 years! Be patient'),
          ['Be patient.']);
    });

    test('Hindi danda and bold endings end a sentence', () {
      final f = SentenceFeeder();
      expect(f.feed('गुरु मजबूत है। शनि '), ['गुरु मजबूत है।']);
      expect(f.feed('गुरु मजबूत है। शनि **धीमा है.** Next'), ['शनि धीमा है.']);
    });

    test('line breaks end bullets and headings', () {
      final f = SentenceFeeder();
      expect(f.feed('**Career**\n- Saturn helps\n- Jup'), ['Career.', 'Saturn helps.']);
      expect(f.finish('**Career**\n- Saturn helps\n- Jupiter too'), ['Jupiter too.']);
    });

    test('a very long sentence is cut at a comma', () {
      final f = SentenceFeeder();
      final long = '${'word ' * 30}, ${'more ' * 30}';
      final out = f.feed(long);
      expect(out, hasLength(1));
      expect(out.single.length, lessThanOrEqualTo(SentenceFeeder.maxLength));
      expect(out.single, endsWith(','));
    });

    test('an answer that starts over is noticed', () {
      final f = SentenceFeeder();
      expect(f.feed('First model says this. And'), ['First model says this.']);
      expect(f.feed('Second model. '), ['Second model.']);
      expect(f.restarted, isTrue);
      expect(f.feed('Second model. Again. '), ['Again.']);
      expect(f.restarted, isFalse);
    });

    test('empty bits and lone symbols are not spoken', () {
      final f = SentenceFeeder();
      expect(f.feed('**\n\n- \nReal text. '), ['Real text.']);
      expect(f.finish('**\n\n- \nReal text. '), isEmpty);
    });
  });
}
