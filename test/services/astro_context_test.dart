import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/astro/ephemeris/ephemeris.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/kundli_providers.dart';
import 'package:grahavani/services/astro_context.dart';

import '../support/test_profile.dart';

/// What the AI is told about a person. The privacy promise shown in the app
/// ("only your calculated chart, gender and questions are sent; never your
/// name, birth date, time or place") is enforced here.
void main() {
  late Ephemeris eph;
  final now = DateTime.utc(2026, 11, 27, 6);

  setUpAll(() {
    TimezoneService.ensureInitialized();
    eph = Ephemeris.fromBytes(File('assets/data/ephemeris.bin').readAsBytesSync());
  });

  String contextFor({bool timeUnknown = false}) {
    final profile = testProfile(timeUnknown: timeUnknown);
    return AstroContext.build(
      profile: profile,
      bundle: buildKundliForProfile(profile, eph),
      now: now,
    );
  }

  test('contains the chart facts the AI answers from', () {
    final c = contextFor();
    expect(c, contains('Lagna: Virgo'));
    expect(c, contains('Moon sign (Rashi): Scorpio'));
    expect(c, contains('Jyeshtha'));
    expect(c, contains('VIMSHOTTARI DASHA'));
    expect(c, contains('Mahadasha: Sun'));
    expect(c, contains('H10: Gemini'));
    expect(c, contains('BIRTH PANCHANG & AVAKHADA'));
  });

  test('PRIVACY: no name, birth date, birth time, place or coordinates', () {
    final c = contextFor();
    for (final forbidden in [
      'Asha', 'Roy', 'Kolkata', 'West Bengal', 'India', 'Asia/',
      '1990', '12 May', '14:30', '02:30', '2:30', '22.57', '88.36', 'Born',
    ]) {
      // Whole words only: "Asha" must not match the nakshatra "Uttara Ashadha".
      final word = RegExp('(?<![A-Za-z0-9])${RegExp.escape(forbidden)}(?![A-Za-z0-9])');
      expect(word.hasMatch(c), isFalse, reason: 'AI context leaks "$forbidden"');
    }
  });

  test('gender is the one personal detail sent, because readings depend on it', () {
    // Spouse significators differ for men and women. Keep this in step with
    // the privacy text in the chat setup screen and More > Privacy.
    expect(contextFor(), contains('Gender: Female'));
  });

  test('includes the natal doshas so the AI can answer questions about them', () {
    final c = contextFor();
    expect(c, contains('DOSHAS (natal)'));
    expect(c, contains('Manglik: Manglik, medium (Mars is in the 4th from the Moon, 12th from Venus)'));
    expect(c, contains('reduced by: Jupiter looks at Mars'));
    expect(c, contains('Kaal Sarp: not present'));
  });

  test('unknown birth time: says so and has no lagna or houses', () {
    final c = contextFor(timeUnknown: true);
    expect(c, contains('Birth time UNKNOWN'));
    expect(c, isNot(contains('Lagna:')));
    expect(c, isNot(contains('HOUSES')));
    // Still no date or time of birth, even the placeholder noon.
    expect(c.contains('12:00'), isFalse);
    expect(c.contains('1990'), isFalse);
  });
}
