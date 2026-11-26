import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/birth_profile.dart';

/// Result of converting a local birth time to UTC.
class ResolvedBirthTime {
  const ResolvedBirthTime({
    required this.utc,
    required this.offset,
    required this.abbreviation,
    required this.isOverride,
    required this.isNonExistentLocalTime,
  });

  /// The birth instant in UTC.
  final DateTime utc;

  /// Clock offset from UTC that applied at the birth place at that moment.
  final Duration offset;

  /// Zone abbreviation, e.g. "IST", "LMT", "+0630". Empty for overrides.
  final String abbreviation;

  /// True when the user typed a manual UTC offset.
  final bool isOverride;

  /// True when the local time did not exist (skipped by a DST change).
  final bool isNonExistentLocalTime;
}

/// Historical time zone handling based on the IANA tz database.
///
/// Uses the offset that was in force at the birth place on the birth date
/// (daylight saving, India's +06:30 war time in 1942-45, old local mean time
/// before standard time zones, etc.).
class TimezoneService {
  static bool _initialized = false;

  static void ensureInitialized() {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    _initialized = true;
  }

  static bool isValidZone(String id) {
    ensureInitialized();
    return tz.timeZoneDatabase.locations.containsKey(id);
  }

  static List<String> allZoneIds() {
    ensureInitialized();
    return tz.timeZoneDatabase.locations.keys.toList()..sort();
  }

  static ResolvedBirthTime resolve({
    required CivilDateTime local,
    required String timezoneId,
    int? overrideOffsetMinutes,
  }) {
    // Wall-clock fields interpreted as if they were UTC; offset applied below.
    final wallAsUtc = DateTime.utc(
        local.year, local.month, local.day, local.hour, local.minute, local.second);

    if (overrideOffsetMinutes != null) {
      final offset = Duration(minutes: overrideOffsetMinutes);
      return ResolvedBirthTime(
        utc: wallAsUtc.subtract(offset),
        offset: offset,
        abbreviation: '',
        isOverride: true,
        isNonExistentLocalTime: false,
      );
    }

    ensureInitialized();
    final loc = tz.getLocation(timezoneId);
    final t = tz.TZDateTime(loc, local.year, local.month, local.day, local.hour,
        local.minute, local.second);
    final shifted = t.year != local.year ||
        t.month != local.month ||
        t.day != local.day ||
        t.hour != local.hour ||
        t.minute != local.minute;
    return ResolvedBirthTime(
      utc: t.toUtc(),
      offset: t.timeZoneOffset,
      abbreviation: t.timeZoneName,
      isOverride: false,
      isNonExistentLocalTime: shifted,
    );
  }

  /// Clock offset in force in zone [timezoneId] at the UTC instant [utc].
  static Duration offsetAt(String timezoneId, DateTime utc) {
    ensureInitialized();
    return tz.TZDateTime.from(utc, tz.getLocation(timezoneId)).timeZoneOffset;
  }

  static ResolvedBirthTime resolveProfile(BirthProfile p) => resolve(
        local: p.birth,
        timezoneId: p.place.timezoneId,
        overrideOffsetMinutes: p.utcOffsetOverrideMinutes,
      );

  /// Formats an offset like "+05:30" or "-03:00" (seconds shown if present,
  /// e.g. LMT "+05:53:28").
  static String formatOffset(Duration d) {
    final sign = d.isNegative ? '-' : '+';
    final total = d.inSeconds.abs();
    final h = total ~/ 3600, m = (total % 3600) ~/ 60, s = total % 60;
    String p(int v) => v.toString().padLeft(2, '0');
    return '$sign${p(h)}:${p(m)}${s != 0 ? ':${p(s)}' : ''}';
  }

  /// Parses "+05:30", "5:30", "-3", "+0545" into minutes. Returns null if invalid.
  static int? parseOffset(String input) {
    final m = RegExp(r'^\s*([+-])?\s*(\d{1,2})(?::?(\d{2}))?\s*$').firstMatch(input);
    if (m == null) return null;
    final h = int.parse(m.group(2)!);
    final min = int.parse(m.group(3) ?? '0');
    if (h > 14 || min > 59) return null;
    final total = h * 60 + min;
    return m.group(1) == '-' ? -total : total;
  }
}
