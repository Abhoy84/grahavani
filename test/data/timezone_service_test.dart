import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/data/geo/timezone_service.dart';
import 'package:grahavani/data/models/birth_profile.dart';

void main() {
  setUpAll(TimezoneService.ensureInitialized);

  ResolvedBirthTime r(CivilDateTime t, String tz, [int? override]) =>
      TimezoneService.resolve(local: t, timezoneId: tz, overrideOffsetMinutes: override);

  test('India standard time', () {
    final res = r(const CivilDateTime(1990, 5, 12, 14, 30), 'Asia/Kolkata');
    expect(res.offset, const Duration(hours: 5, minutes: 30));
    expect(res.utc, DateTime.utc(1990, 5, 12, 9, 0));
  });

  test('India war time 1943 was +06:30', () {
    final res = r(const CivilDateTime(1943, 6, 1, 10, 0), 'Asia/Kolkata');
    expect(res.offset, const Duration(hours: 6, minutes: 30));
  });

  test('New York daylight saving vs standard', () {
    expect(r(const CivilDateTime(2000, 7, 1, 12), 'America/New_York').offset,
        const Duration(hours: -4));
    expect(r(const CivilDateTime(2000, 1, 1, 12), 'America/New_York').offset,
        const Duration(hours: -5));
  });

  test('detects a local time skipped by DST', () {
    final res = r(const CivilDateTime(2021, 3, 14, 2, 30), 'America/New_York');
    expect(res.isNonExistentLocalTime, isTrue);
    final ok = r(const CivilDateTime(2021, 3, 14, 4, 30), 'America/New_York');
    expect(ok.isNonExistentLocalTime, isFalse);
  });

  test('manual override is used instead of the database', () {
    final res = r(const CivilDateTime(1900, 1, 1, 6, 0), 'Asia/Kolkata', 353);
    expect(res.isOverride, isTrue);
    expect(res.utc, DateTime.utc(1900, 1, 1, 0, 7));
  });

  test('parse and format offsets', () {
    expect(TimezoneService.parseOffset('+05:30'), 330);
    expect(TimezoneService.parseOffset('5:30'), 330);
    expect(TimezoneService.parseOffset('-04:00'), -240);
    expect(TimezoneService.parseOffset('+0545'), 345);
    expect(TimezoneService.parseOffset('-3'), -180);
    expect(TimezoneService.parseOffset('abc'), isNull);
    expect(TimezoneService.parseOffset('+15:00'), isNull);
    expect(TimezoneService.formatOffset(const Duration(minutes: 330)), '+05:30');
    expect(TimezoneService.formatOffset(const Duration(minutes: -240)), '-04:00');
    expect(TimezoneService.formatOffset(const Duration(hours: 5, minutes: 53, seconds: 28)),
        '+05:53:28');
  });
}
