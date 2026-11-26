import 'astro_math.dart';
import 'ayanamsa.dart';
import 'constants.dart';
import 'ephemeris/ephemeris.dart';
import 'panchang.dart';
import 'sun_times.dart';
import 'time/julian.dart';

/// A stretch of time (UTC).
class TimeRange {
  const TimeRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
  Duration get length => end.difference(start);
}

/// One tithi, nakshatra, yoga or karana and when it runs (UTC).
class ElementSpan extends TimeRange {
  const ElementSpan(this.index, this.name, super.start, super.end);

  /// Tithi 0..29, nakshatra/yoga 0..26, karana 0..59.
  final int index;
  final String name;
}

enum ChoghadiyaKind {
  udveg('Udveg', false),
  char('Char', true),
  labh('Labh', true),
  amrit('Amrit', true),
  kaal('Kaal', false),
  shubh('Shubh', true),
  rog('Rog', false);

  const ChoghadiyaKind(this.label, this.good);
  final String label;

  /// Amrit, Shubh, Labh and Char are favourable; Udveg, Kaal and Rog are not.
  final bool good;
}

class Choghadiya extends TimeRange {
  const Choghadiya(this.kind, super.start, super.end);
  final ChoghadiyaKind kind;
}

/// The Panchang of one civil day at one place, from sunrise to the next
/// sunrise: the five limbs with their ending times, the lunar month, and the
/// daily muhurtas (Rahu Kaal, Yamaganda, Gulika, Abhijit, Choghadiya...).
class DailyPanchang {
  const DailyPanchang({
    required this.year,
    required this.month,
    required this.day,
    required this.utcOffset,
    required this.sunrise,
    required this.sunset,
    required this.nextSunrise,
    required this.varaIndex,
    required this.tithis,
    required this.nakshatras,
    required this.yogas,
    required this.karanas,
    required this.sunSign,
    required this.moonSign,
    required this.amantaMonth,
    required this.adhikMasa,
    required this.rahuKaal,
    required this.yamaganda,
    required this.gulika,
    required this.abhijit,
    required this.brahmaMuhurta,
    required this.dayChoghadiya,
    required this.nightChoghadiya,
  });

  final int year, month, day;
  final Duration utcOffset;

  /// Null in polar day or night; timings that need them are then null/empty.
  final DateTime? sunrise;
  final DateTime? sunset;
  final DateTime? nextSunrise;

  /// 0 = Sunday .. 6 = Saturday.
  final int varaIndex;

  /// Each list starts with the element running at sunrise and covers the day
  /// up to the next sunrise; the last item may end after it.
  final List<ElementSpan> tithis;
  final List<ElementSpan> nakshatras;
  final List<ElementSpan> yogas;
  final List<ElementSpan> karanas;

  /// Sidereal signs at sunrise.
  final int sunSign;
  final int moonSign;

  /// Amanta lunar month 0..11 (0 = Chaitra) running at sunrise.
  final int amantaMonth;
  final bool adhikMasa;

  final TimeRange? rahuKaal;
  final TimeRange? yamaganda;
  final TimeRange? gulika;
  final TimeRange? abhijit;
  final TimeRange? brahmaMuhurta;
  final List<Choghadiya> dayChoghadiya;
  final List<Choghadiya> nightChoghadiya;

  String get varaName => Panchang.varaNames[varaIndex];
  Graha get varaLord => Panchang.varaLords[varaIndex];

  /// Paksha at sunrise.
  Paksha get paksha => tithis.first.index < 15 ? Paksha.shukla : Paksha.krishna;

  String get amantaMonthName => monthNames[amantaMonth];

  /// North Indian (Purnimanta) month: one ahead during Krishna paksha.
  String get purnimantaMonthName =>
      monthNames[paksha == Paksha.krishna
          ? (amantaMonth + 1) % 12
          : amantaMonth];

  static const monthNames = [
    'Chaitra',
    'Vaishakha',
    'Jyeshtha',
    'Ashadha',
    'Shravana',
    'Bhadrapada',
    'Ashwin',
    'Kartika',
    'Margashirsha',
    'Pausha',
    'Magha',
    'Phalguna',
  ];

  /// "Shukla Panchami", "Purnima", "Krishna Dwitiya", "Amavasya".
  static String tithiName(int index) {
    final n = index + 1;
    if (n == 15) return 'Purnima';
    if (n == 30) return 'Amavasya';
    return '${n <= 15 ? 'Shukla' : 'Krishna'} ${Panchang.tithiNames[(n - 1) % 15]}';
  }

  // Rahu Kaal, Yamaganda and Gulika: which eighth of the daytime (0-based)
  // they occupy, Sunday first.
  static const _rahuPart = [7, 1, 6, 4, 5, 3, 2];
  static const _yamaPart = [4, 3, 2, 1, 0, 6, 5];
  static const _gulikaPart = [6, 5, 4, 3, 2, 1, 0];

  // Choghadiya: first period of the day / night by weekday, as an index into
  // ChoghadiyaKind.values. Day periods advance by 1, night periods by -2.
  static const _dayStart = [0, 3, 6, 2, 5, 1, 4];
  static const _nightStart = [5, 1, 4, 0, 3, 6, 2];

  /// Panchang of the civil date [year]-[month]-[day] at the given place.
  /// [utcOffset] is the clock offset in force there on that date.
  static DailyPanchang compute({
    required Ephemeris ephemeris,
    required int year,
    required int month,
    required int day,
    required double latitude,
    required double longitudeEast,
    required Duration utcOffset,
  }) {
    final midnight = DateTime.utc(year, month, day).subtract(utcOffset);
    SunTimes times(DateTime m) => SunRiseSet.forDay(
      ephemeris: ephemeris,
      localMidnightUtc: m,
      latitude: latitude,
      longitudeEast: longitudeEast,
    );
    final today = times(midnight);
    final tomorrow = times(midnight.add(const Duration(days: 1)));

    final start = today.sunrise ?? midnight;
    final end = tomorrow.sunrise ?? midnight.add(const Duration(days: 1));
    final calc = _Calc(ephemeris);
    final jd0 = Julian.fromUtc(start);
    final jd1 = Julian.fromUtc(end);

    List<ElementSpan> spans(int Function(double) f, String Function(int) name) {
      final out = <ElementSpan>[];
      var jd = jd0;
      while (jd < jd1 && out.length < 6) {
        final idx = f(jd + 1e-7);
        final next = calc.nextChange(f, jd, idx);
        out.add(
          ElementSpan(idx, name(idx), Julian.toUtc(jd), Julian.toUtc(next)),
        );
        jd = next;
      }
      return out;
    }

    final tithis = spans(calc.tithi, tithiName);
    final nakshatras = spans(calc.nakshatra, (i) => Nakshatra.names[i]);
    final yogas = spans(calc.yoga, (i) => Panchang.yogaNames[i]);
    final karanas = spans(calc.karana, Panchang.karanaNameAt);

    // Lunar month: Sun's sign at the new moon that began it.
    final newMoon = calc.newMoonBefore(jd0);
    final monthSign = calc.sunSign(newMoon);
    final nextNewMoon = calc.newMoonBefore(newMoon + 31);
    final adhik = calc.sunSign(nextNewMoon) == monthSign;

    final vara = DateTime.utc(year, month, day).weekday % 7;

    TimeRange? part(List<int> table) {
      final rise = today.sunrise, set = today.sunset;
      if (rise == null || set == null) return null;
      final eighth = set.difference(rise) ~/ 8;
      final s = rise.add(eighth * table[vara]);
      return TimeRange(s, s.add(eighth));
    }

    TimeRange? abhijit;
    TimeRange? brahma;
    final dayChog = <Choghadiya>[];
    final nightChog = <Choghadiya>[];
    final rise = today.sunrise, set = today.sunset, nextRise = tomorrow.sunrise;
    if (rise != null && set != null) {
      final dayLen = set.difference(rise);
      final mid = rise.add(dayLen ~/ 2);
      final muhurta = dayLen ~/ 15;
      abhijit = TimeRange(mid.subtract(muhurta ~/ 2), mid.add(muhurta ~/ 2));
      final eighth = dayLen ~/ 8;
      for (var i = 0; i < 8; i++) {
        dayChog.add(
          Choghadiya(
            ChoghadiyaKind.values[(_dayStart[vara] + i) % 7],
            rise.add(eighth * i),
            i == 7 ? set : rise.add(eighth * (i + 1)),
          ),
        );
      }
      if (nextRise != null) {
        final night = nextRise.difference(set);
        final nightMuhurta = night ~/ 15;
        brahma = TimeRange(
          rise.subtract(nightMuhurta * 2),
          rise.subtract(nightMuhurta),
        );
        final nEighth = night ~/ 8;
        for (var i = 0; i < 8; i++) {
          nightChog.add(
            Choghadiya(
              ChoghadiyaKind.values[((_nightStart[vara] - 2 * i) % 7 + 7) % 7],
              set.add(nEighth * i),
              i == 7 ? nextRise : set.add(nEighth * (i + 1)),
            ),
          );
        }
      }
    }

    return DailyPanchang(
      year: year,
      month: month,
      day: day,
      utcOffset: utcOffset,
      sunrise: today.sunrise,
      sunset: today.sunset,
      nextSunrise: tomorrow.sunrise,
      varaIndex: vara,
      tithis: tithis,
      nakshatras: nakshatras,
      yogas: yogas,
      karanas: karanas,
      sunSign: calc.sunSign(jd0),
      moonSign: (calc.moonSid(jd0) / 30).floor() % 12,
      amantaMonth: (monthSign + 1) % 12,
      adhikMasa: adhik,
      rahuKaal: part(_rahuPart),
      yamaganda: part(_yamaPart),
      gulika: part(_gulikaPart),
      abhijit: abhijit,
      brahmaMuhurta: brahma,
      dayChoghadiya: dayChog,
      nightChoghadiya: nightChog,
    );
  }
}

/// Sidereal Sun/Moon helpers and change finding.
class _Calc {
  _Calc(this.e);

  final Ephemeris e;

  double sunSid(double jd) =>
      AstroMath.norm360(e.tropical(Graha.sun, jd).longitude - Lahiri.at(jd));
  double moonSid(double jd) =>
      AstroMath.norm360(e.tropical(Graha.moon, jd).longitude - Lahiri.at(jd));
  double elongation(double jd) => AstroMath.norm360(moonSid(jd) - sunSid(jd));

  int sunSign(double jd) => (sunSid(jd) / 30).floor() % 12;
  int tithi(double jd) => (elongation(jd) / 12).floor() % 30;
  int karana(double jd) => (elongation(jd) / 6).floor() % 60;
  int nakshatra(double jd) => (moonSid(jd) / Nakshatra.span).floor() % 27;
  int yoga(double jd) =>
      (AstroMath.norm360(moonSid(jd) + sunSid(jd)) / Nakshatra.span).floor() %
      27;

  /// First moment after [from] when [f] stops being [idx]. Every limb lasts
  /// longer than an hour, so hourly steps never skip a change.
  double nextChange(int Function(double) f, double from, int idx) {
    const step = 1 / 24;
    var lo = from;
    var hi = from + step;
    var guard = 0;
    while (f(hi) == idx && guard++ < 24 * 5) {
      lo = hi;
      hi += step;
    }
    for (var i = 0; i < 24; i++) {
      final mid = (lo + hi) / 2;
      if (f(mid) == idx) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return hi;
  }

  /// The last new moon (Sun-Moon conjunction) at or before [jd].
  double newMoonBefore(double jd) {
    double refine(double t) {
      for (var i = 0; i < 6; i++) {
        t -= AstroMath.norm180(elongation(t)) / 12.19;
      }
      return t;
    }

    final t = refine(jd - elongation(jd) / 12.19);
    return t > jd ? refine(t - 29.530588) : t;
  }
}
