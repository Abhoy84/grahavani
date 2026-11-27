import 'dart:math' as math;

import 'astro_math.dart';
import 'ayanamsa.dart';
import 'constants.dart';
import 'ephemeris/ephemeris.dart';
import 'kundli.dart';
import 'time/julian.dart';

// ====================================================================
// Manglik (Kuja) dosha
// ====================================================================

enum ManglikLevel { none, low, medium, high }

/// Mars counted from one reference point (Lagna, Moon or Venus).
class ManglikReference {
  const ManglikReference(this.from, this.house, this.manglik);

  /// "Lagna", "Moon" or "Venus".
  final String from;

  /// House of Mars counted from that point, 1..12.
  final int house;

  /// True when [house] is one of [ManglikAnalysis.houses].
  final bool manglik;

  /// For sentences: "the Lagna", "the Moon", "Venus".
  String get label => from == 'Venus' ? from : 'the $from';
}

/// Mars placement check. Mars in the 1st, 2nd, 4th, 7th, 8th or 12th house
/// from the Lagna, the Moon or Venus makes a person Manglik; the more of the
/// three references agree, the stronger it is read. Classical exceptions
/// (parihara) reduce it. Traditions differ on the houses (some leave out the
/// 2nd, some the 1st) and on the exceptions; this uses the common North
/// Indian set and the same houses as Kundli Milan.
class ManglikAnalysis {
  const ManglikAnalysis({
    required this.references,
    required this.reliefs,
    required this.marsSign,
  });

  static const houses = {1, 2, 4, 7, 8, 12};

  final List<ManglikReference> references;

  /// Why the dosha is reduced (empty when it is not, or when there is none).
  final List<String> reliefs;
  final int marsSign;

  int get count => references.where((r) => r.manglik).length;

  /// Mars sits in a Manglik house from at least one reference point.
  bool get present => count > 0;

  /// Strength from the number of agreeing references (before exceptions).
  ManglikLevel get level => switch (count) {
        0 => ManglikLevel.none,
        1 => ManglikLevel.low,
        2 => ManglikLevel.medium,
        _ => ManglikLevel.high,
      };

  /// Strength after the exceptions: one step lower when any apply.
  ManglikLevel get effectiveLevel {
    if (reliefs.isEmpty) return level;
    return ManglikLevel.values[math.max(0, level.index - 1)];
  }

  bool get reduced => present && reliefs.isNotEmpty;

  /// A one-line fact for the AI chat and the summary card.
  String get summary {
    if (!present) return 'not Manglik';
    final where = [
      for (final r in references)
        if (r.manglik) '${_ordinal(r.house)} from ${r.label}',
    ].join(', ');
    final base = 'Manglik, ${level.name} (Mars is in the $where)';
    return reliefs.isEmpty ? base : '$base; reduced by: ${reliefs.join('; ')}';
  }

  // House -> signs where Mars in that house is a classical exception.
  static const _signExceptions = {
    1: {0}, // Aries
    2: {2, 5}, // Gemini, Virgo
    4: {0, 7}, // Aries, Scorpio
    7: {3, 9}, // Cancer, Capricorn
    8: {8, 11}, // Sagittarius, Pisces
    12: {1, 6}, // Taurus, Libra
  };

  factory ManglikAnalysis.of(Kundli k) {
    final mars = k.planet(Graha.mars);
    final venus = k.planet(Graha.venus);

    int fromSign(int sign) => (mars.sign - sign + 12) % 12 + 1;
    final refs = <ManglikReference>[
      if (mars.house != null) ManglikReference('Lagna', mars.house!, houses.contains(mars.house)),
      ManglikReference('Moon', k.houseFromMoon(mars), houses.contains(k.houseFromMoon(mars))),
      ManglikReference('Venus', fromSign(venus.sign), houses.contains(fromSign(venus.sign))),
    ];

    final reliefs = <String>[];
    if (refs.any((r) => r.manglik)) {
      final s = mars.sign;
      final name = Rashi.names[s];
      if (s == 0 || s == 7) reliefs.add('Mars is in its own sign, $name');
      if (s == 9) reliefs.add('Mars is exalted in Capricorn');
      if (k.planet(Graha.jupiter).sign == s) reliefs.add('Mars is with Jupiter');
      if (k.moon.sign == s) reliefs.add('Mars is with the Moon');
      // Jupiter's full aspects fall on the 5th, 7th and 9th signs from it.
      if ({4, 6, 8}.contains((s - k.planet(Graha.jupiter).sign + 12) % 12)) {
        reliefs.add('Jupiter looks at Mars');
      }
      // The sign exception is read in the house that decides the dosha: the
      // Lagna when the birth time is known, otherwise the Moon.
      final decisive = refs.first;
      if (_signExceptions[decisive.house]?.contains(s) ?? false) {
        reliefs.add('Mars in the ${_ordinal(decisive.house)} house in $name is a classical exception');
      }
    }
    return ManglikAnalysis(references: refs, reliefs: reliefs, marsSign: mars.sign);
  }
}

String _ordinal(int n) => switch (n) {
      1 => '1st',
      2 => '2nd',
      3 => '3rd',
      _ => '${n}th',
    };

// ====================================================================
// Kaal Sarp dosha
// ====================================================================

enum KaalSarpKind { none, partial, full }

/// Kaal Sarp: the seven planets (Sun to Saturn) all on one side of the
/// Rahu-Ketu axis. "Partial" means exactly one planet is outside it. The mean
/// node is used, as everywhere else in the app.
class KaalSarpAnalysis {
  const KaalSarpAnalysis({
    required this.kind,
    required this.forwardFromRahu,
    required this.outside,
    required this.nearAxis,
    required this.rahuHouse,
  });

  final KaalSarpKind kind;

  /// True when the planets lie between Rahu and Ketu going forward through
  /// the signs from Rahu; false when they lie between Ketu and Rahu.
  final bool forwardFromRahu;

  /// For a partial dosha, the planet outside the axis.
  final List<Graha> outside;

  /// Planets within 3 degrees of Rahu or Ketu: the reading is borderline.
  final List<Graha> nearAxis;

  /// Whole-sign house of Rahu from the Lagna, or null without a birth time.
  final int? rahuHouse;

  bool get present => kind != KaalSarpKind.none;

  /// A one-line fact for the AI chat and the summary card.
  String get summary => switch (kind) {
        KaalSarpKind.none => 'not present',
        KaalSarpKind.full =>
          '${typeName ?? 'present'}: all seven planets lie between Rahu and Ketu',
        KaalSarpKind.partial =>
          'partial: ${outside.map((g) => g.label).join(', ')} lies outside the Rahu-Ketu axis',
      };

  /// The twelve classical types, named by the house Rahu is in.
  static const typeNames = [
    'Anant', 'Kulik', 'Vasuki', 'Shankhpal', 'Padma', 'Mahapadma',
    'Takshak', 'Karkotak', 'Shankhchud', 'Ghatak', 'Vishdhar', 'Sheshnag',
  ];

  /// e.g. "Vasuki Kaal Sarp" (Rahu in the 3rd, Ketu in the 9th), or null when
  /// the dosha is absent or the birth time (so Rahu's house) is unknown.
  String? get typeName =>
      present && rahuHouse != null ? '${typeNames[rahuHouse! - 1]} Kaal Sarp' : null;

  static const _planets = [
    Graha.sun, Graha.moon, Graha.mars, Graha.mercury,
    Graha.jupiter, Graha.venus, Graha.saturn,
  ];

  factory KaalSarpAnalysis.of(Kundli k) {
    final rahu = k.planet(Graha.rahu).longitude;
    final forward = <Graha>[], backward = <Graha>[], near = <Graha>[];
    for (final g in _planets) {
      final d = AstroMath.norm360(k.planet(g).longitude - rahu);
      (d < 180 ? forward : backward).add(g);
      if (d < 3 || d > 357 || (d - 180).abs() < 3) near.add(g);
    }
    final majority = forward.length >= backward.length ? forward : backward;
    final minority = identical(majority, forward) ? backward : forward;
    final kind = minority.isEmpty
        ? KaalSarpKind.full
        : minority.length == 1
            ? KaalSarpKind.partial
            : KaalSarpKind.none;
    return KaalSarpAnalysis(
      kind: kind,
      forwardFromRahu: identical(majority, forward),
      outside: kind == KaalSarpKind.partial ? minority : const [],
      nearAxis: kind == KaalSarpKind.none ? const [] : near,
      rahuHouse: k.planet(Graha.rahu).house,
    );
  }
}

// ====================================================================
// Sade Sati and Dhaiya
// ====================================================================

/// Saturn's seven-and-a-half-year passage over the 12th, 1st and 2nd signs
/// from the natal Moon.
enum SadeSatiPhase {
  rising('Rising phase', 'Saturn in the 12th sign from your Moon'),
  peak('Peak phase', 'Saturn over your Moon sign'),
  setting('Setting phase', 'Saturn in the 2nd sign from your Moon');

  const SadeSatiPhase(this.label, this.description);
  final String label;
  final String description;
}

/// Saturn in the 4th (Kantaka) or 8th (Ashtama) sign from the Moon.
enum DhaiyaKind {
  none('None'),
  fourth('Kantaka Shani (Saturn in the 4th from the Moon)'),
  eighth('Ashtama Shani (Saturn in the 8th from the Moon)');

  const DhaiyaKind(this.label);
  final String label;
}

/// One complete Sade Sati. The dates are Saturn's FIRST entry into each sign
/// and its LAST exit from the final one. Saturn's retrograde motion can step
/// back over a boundary for a few months, so the phases can overlap briefly.
class SadeSatiCycle {
  const SadeSatiCycle({
    required this.start,
    required this.peakStart,
    required this.settingStart,
    required this.end,
  });

  final DateTime start;
  final DateTime peakStart;
  final DateTime settingStart;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
}

abstract final class SadeSati {
  /// Phase for Saturn in sign [relativeSign] counted from the Moon sign
  /// (0 = same sign). Null outside Sade Sati.
  static SadeSatiPhase? phaseOf(int relativeSign) => switch (relativeSign) {
        11 => SadeSatiPhase.rising,
        0 => SadeSatiPhase.peak,
        1 => SadeSatiPhase.setting,
        _ => null,
      };

  static DhaiyaKind dhaiyaOf(int relativeSign) => switch (relativeSign) {
        3 => DhaiyaKind.fourth,
        7 => DhaiyaKind.eighth,
        _ => DhaiyaKind.none,
      };

  /// Gaps shorter than this between visits to the three signs are Saturn's
  /// retrograde dips, not the end of a Sade Sati (the next one is ~22 years on).
  static const _mergeGap = Duration(days: 730);
  static const _step = 3.0; // days; Saturn never crosses two signs in 3 days

  static double _saturnSidereal(Ephemeris e, double jd) =>
      AstroMath.norm360(e.tropical(Graha.saturn, jd).longitude - Lahiri.at(jd));

  static int _relativeSign(Ephemeris e, int moonSign, double jd) =>
      ((_saturnSidereal(e, jd) ~/ 30) - moonSign + 12) % 12;

  /// Every COMPLETE Sade Sati for [moonSign] between [from] and [to]. A cycle
  /// still running at either end of the range is left out, so choose [from]
  /// at least 10 years before the date you care about.
  static List<SadeSatiCycle> cycles({
    required Ephemeris ephemeris,
    required int moonSign,
    required DateTime from,
    required DateTime to,
  }) {
    final jd0 = math.max(Julian.fromUtc(from), ephemeris.jdStart);
    final jd1 = math.min(Julian.fromUtc(to), ephemeris.jdEnd);
    if (jd1 <= jd0) return const [];

    // 1. Runs of constant relative sign, with exact change times.
    final runs = <({double start, double end, int rel})>[];
    var runStart = jd0;
    var prev = _relativeSign(ephemeris, moonSign, jd0);
    var prevAt = jd0; // the last sample time, where the sign was still [prev]
    for (var t = jd0 + _step;; t += _step) {
      final at = math.min(t, jd1);
      final r = _relativeSign(ephemeris, moonSign, at);
      if (r != prev) {
        var lo = prevAt, hi = at;
        for (var i = 0; i < 40; i++) {
          final mid = (lo + hi) / 2;
          if (_relativeSign(ephemeris, moonSign, mid) == prev) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        runs.add((start: runStart, end: hi, rel: prev));
        runStart = hi;
        prev = r;
      }
      prevAt = at;
      if (at >= jd1) break;
    }
    runs.add((start: runStart, end: jd1, rel: prev));

    // 2. Merge visits to the 12th/1st/2nd signs into cycles.
    final gapDays = _mergeGap.inDays.toDouble();
    final out = <SadeSatiCycle>[];
    double? start, end, peak, setting;
    void finish() {
      // Skip cycles cut off by the range, or that never reached both phases.
      if (start != null && end != null && peak != null && setting != null &&
          start! > jd0 && end! < jd1) {
        out.add(SadeSatiCycle(
          start: Julian.toUtc(start!),
          peakStart: Julian.toUtc(peak!),
          settingStart: Julian.toUtc(setting!),
          end: Julian.toUtc(end!),
        ));
      }
      start = end = peak = setting = null;
    }

    for (final run in runs) {
      if (phaseOf(run.rel) == null) continue;
      if (start != null && run.start - end! > gapDays) finish();
      start ??= run.start;
      end = run.end;
      if (run.rel == 0) peak ??= run.start;
      if (run.rel == 1) setting ??= run.start;
    }
    // The last cycle is finished too; finish() drops it if the range cut it off.
    finish();
    return out;
  }
}

/// Where the person stands in Saturn's transit, on a given day.
class SadeSatiReport {
  const SadeSatiReport({
    required this.now,
    required this.saturnSign,
    required this.saturnRetrograde,
    required this.relativeSign,
    required this.cycles,
  });

  final DateTime now;

  /// Saturn's current sidereal sign 0..11.
  final int saturnSign;
  final bool saturnRetrograde;

  /// Saturn's sign counted from the natal Moon sign (0 = same sign).
  final int relativeSign;

  /// Complete cycles that end after the birth, oldest first.
  final List<SadeSatiCycle> cycles;

  SadeSatiPhase? get phase => SadeSati.phaseOf(relativeSign);
  bool get active => phase != null;
  DhaiyaKind get dhaiya => SadeSati.dhaiyaOf(relativeSign);

  SadeSatiCycle? get current {
    for (final c in cycles) {
      if (c.contains(now)) return c;
    }
    return null;
  }

  /// Saturn has briefly stepped back out of the three signs inside a cycle.
  bool get pausedInCycle => current != null && !active;

  List<SadeSatiCycle> get past => [for (final c in cycles) if (!c.end.isAfter(now)) c];

  SadeSatiCycle? get next {
    for (final c in cycles) {
      if (c.start.isAfter(now)) return c;
    }
    return null;
  }
}

// ====================================================================
// All three together
// ====================================================================

class DoshaReport {
  const DoshaReport({
    required this.manglik,
    required this.kaalSarp,
    required this.sadeSati,
  });

  final ManglikAnalysis manglik;
  final KaalSarpAnalysis kaalSarp;
  final SadeSatiReport sadeSati;

  /// [now] must be a UTC [DateTime] within the ephemeris range.
  factory DoshaReport.build({
    required Kundli kundli,
    required Ephemeris ephemeris,
    required DateTime now,
  }) {
    final moonSign = kundli.moon.sign;
    final jd = Julian.fromUtc(now);
    final saturn = ephemeris.tropical(Graha.saturn, jd);
    final satSign = (AstroMath.norm360(saturn.longitude - Lahiri.at(jd)) ~/ 30);

    final cycles = SadeSati.cycles(
      ephemeris: ephemeris,
      moonSign: moonSign,
      from: kundli.birthUtc.subtract(const Duration(days: 365 * 10)),
      to: now.add(const Duration(days: 365 * 40)),
    );
    return DoshaReport(
      manglik: ManglikAnalysis.of(kundli),
      kaalSarp: KaalSarpAnalysis.of(kundli),
      sadeSati: SadeSatiReport(
        now: now,
        saturnSign: satSign,
        saturnRetrograde: saturn.speed - Lahiri.ratePerDay(jd) < 0,
        relativeSign: (satSign - moonSign + 12) % 12,
        cycles: [for (final c in cycles) if (c.end.isAfter(kundli.birthUtc)) c],
      ),
    );
  }
}
