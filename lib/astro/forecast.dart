import 'dart:math' as math;

import 'constants.dart';
import 'dosha.dart';
import 'ephemeris/ephemeris.dart';
import 'kundli.dart';
import 'time/julian.dart';
import 'transits.dart';

/// Forecasts for today, this week, this month and this year from Vedic
/// transits (Gochar): where the planets are now, counted from the person's
/// birth Moon sign, plus the daily star strength (Tara bala) and the running
/// dasha. Rule-based: the same chart and date always give the same reading.

enum ForecastPeriod {
  day('Today'),
  week('Week'),
  month('Month'),
  year('Year');

  const ForecastPeriod(this.label);
  final String label;
}

/// Classical Gochar results (Phaladeepika): houses counted from the natal
/// Moon where each planet's transit is favourable.
abstract final class Gochar {
  static const favourableHouses = {
    Graha.sun: {3, 6, 10, 11},
    Graha.moon: {1, 3, 6, 7, 10, 11},
    Graha.mars: {3, 6, 11},
    Graha.mercury: {2, 4, 6, 8, 10, 11},
    Graha.jupiter: {2, 5, 7, 9, 11},
    Graha.venus: {1, 2, 3, 4, 5, 8, 9, 11, 12},
    Graha.saturn: {3, 6, 11},
    Graha.rahu: {3, 6, 11},
    Graha.ketu: {3, 6, 11},
  };

  static bool favourable(Graha g, int houseFromMoon) =>
      favourableHouses[g]!.contains(houseFromMoon);

  /// House (1..12) of [sign] counted from [moonSign].
  static int houseFrom(int moonSign, int sign) => (sign - moonSign + 12) % 12 + 1;
}

/// The nine taras: the day's nakshatra counted from the birth nakshatra.
enum Tara {
  janma('Janma', 'your birth star: a sensitive day, best kept simple', 0),
  sampat('Sampat', 'wealth: good for money matters and purchases', 1),
  vipat('Vipat', 'obstacles: not the day to start important things', -1),
  kshema('Kshema', 'well-being: a comfortable, supportive day', 1),
  pratyak('Pratyak', 'resistance: expect some friction and stay calm', -1),
  sadhana('Sadhana', 'achievement: good for effort and goals', 1),
  naidhana('Naidhana', 'a heavy day: rest more and avoid risks', -1),
  mitra('Mitra', 'friendship: good for meeting people', 1),
  paramaMitra('Parama Mitra', 'close friendship: a good day for important work', 1);

  const Tara(this.label, this.meaning, this.score);
  final String label;
  final String meaning;

  /// +1 favourable, -1 unfavourable, 0 mixed.
  final int score;

  static Tara of({required int birthNakshatra, required int dayNakshatra}) =>
      values[((dayNakshatra - birthNakshatra + 27) % 27) % 9];
}

/// A planet's transit and what it means for this person.
class Influence {
  const Influence({required this.graha, required this.sign, required this.house, required this.favourable});

  final Graha graha;
  final int sign;

  /// House counted from the natal Moon, 1..12.
  final int house;
  final bool favourable;

  String get text => ForecastTexts.influence(graha, house, favourable);
  String get topic => ForecastTexts.houseTopics[house - 1];
}

class ForecastEvent {
  const ForecastEvent({required this.at, required this.text, this.favourable});

  final DateTime at; // UTC
  final String text;

  /// True / false when the event clearly helps or asks for care; null if neutral.
  final bool? favourable;
}

/// One day inside a week forecast.
class DayRating {
  const DayRating({
    required this.date,
    required this.rating,
    required this.moonHouse,
    required this.tara,
  });

  /// Local calendar date (as a UTC midnight carrying y/m/d).
  final DateTime date;
  final int rating;
  final int moonHouse;
  final Tara tara;

  bool get chandrashtama => moonHouse == 8;
}

class PeriodForecast {
  const PeriodForecast({
    required this.period,
    required this.firstDay,
    required this.lastDay,
    required this.rating,
    required this.summary,
    required this.influences,
    required this.events,
    required this.dashaNote,
    this.days = const [],
    this.tara,
    this.chandrashtama = false,
  });

  final ForecastPeriod period;

  /// First and last local calendar dates covered (UTC midnights carrying y/m/d).
  final DateTime firstDay;
  final DateTime lastDay;

  /// 1 (go gently) .. 5 (very favourable).
  final int rating;
  final String summary;
  final List<Influence> influences;
  final List<ForecastEvent> events;
  final String dashaNote;

  /// Week only: the seven days.
  final List<DayRating> days;

  /// Day only.
  final Tara? tara;
  final bool chandrashtama;

  String get ratingLabel => ForecastTexts.ratingLabels[rating - 1];

  /// Topics the period supports, from its favourable influences. A topic with
  /// both a favourable and an unfavourable influence is mixed and is left out
  /// of both lists (the planet lines still explain it).
  List<String> get favours => _topics(favourable: true);

  /// Topics that need care, from its unfavourable influences (mixed ones left out).
  List<String> get takeCare => _topics(favourable: false);

  List<String> _topics({required bool favourable}) {
    final good = {for (final i in influences) if (i.favourable) i.topic};
    final care = {for (final i in influences) if (!i.favourable) i.topic};
    final mine = favourable ? good : care;
    return [for (final t in mine) if (!good.contains(t) || !care.contains(t)) t];
  }
}

class ForecastSet {
  const ForecastSet({required this.day, required this.week, required this.month, required this.year, required this.utcOffset});

  final PeriodForecast day;
  final PeriodForecast week;
  final PeriodForecast month;
  final PeriodForecast year;

  /// Clock offset used for the local dates.
  final Duration utcOffset;

  PeriodForecast of(ForecastPeriod p) => switch (p) {
        ForecastPeriod.day => day,
        ForecastPeriod.week => week,
        ForecastPeriod.month => month,
        ForecastPeriod.year => year,
      };
}

class Forecaster {
  Forecaster({required this.ephemeris, required this.natal, required this.utcOffset});

  final Ephemeris ephemeris;
  final Kundli natal;

  /// The clock offset where the person is, for local days and months.
  final Duration utcOffset;

  int get _moonSign => natal.moon.sign;

  /// UTC instant of local midnight at the start of the local date [d].
  DateTime _midnight(DateTime d) => DateTime.utc(d.year, d.month, d.day).subtract(utcOffset);

  DateTime _noon(DateTime d) => _midnight(d).add(const Duration(hours: 12));

  DateTime _localDate(DateTime utc) {
    final t = utc.add(utcOffset);
    return DateTime.utc(t.year, t.month, t.day);
  }

  Influence _influence(Graha g, DateTime at) {
    final sign = Transits.signAt(ephemeris, g, at);
    final house = Gochar.houseFrom(_moonSign, sign);
    return Influence(graha: g, sign: sign, house: house, favourable: Gochar.favourable(g, house));
  }

  int _nakshatraAt(DateTime at) =>
      (Transits.sidereal(ephemeris, Graha.moon, Julian.fromUtc(at)) / Nakshatra.span).floor() % 27;

  static int _clampRating(num x) => x.round().clamp(1, 5);

  /// Score in -maxAbs..+maxAbs mapped onto 1..5 (0 -> 3).
  static int _rating(double score, double maxAbs) => _clampRating(3 + score / maxAbs * 2);

  DayRating _dayRating(DateTime date) {
    final noon = _noon(date);
    final moon = _influence(Graha.moon, noon);
    final tara = Tara.of(birthNakshatra: natal.moon.nakshatra, dayNakshatra: _nakshatraAt(noon));
    final moonScore = moon.house == 8 ? -2 : (moon.favourable ? 1 : -1);
    return DayRating(
      date: date,
      rating: _clampRating(3 + moonScore + tara.score),
      moonHouse: moon.house,
      tara: tara,
    );
  }

  String _dashaNote(DateTime at) {
    final r = natal.dasha.at(at);
    if (r == null) return '';
    return 'Running dasha: ${r.maha.lord.label} mahadasha, ${r.antar.lord.label} antardasha.';
  }

  List<ForecastEvent> _ingressEvents(List<Graha> grahas, DateTime from, DateTime to) => [
        for (final g in grahas)
          for (final i in Transits.ingresses(ephemeris, g, from, to))
            ForecastEvent(
              at: i.at,
              // Rahu and Ketu always move backwards through the signs, so for
              // them that is simply "enters".
              text: '${g.label} ${i.backwards && !g.isNode ? 'moves back into' : 'enters'} '
                  '${Rashi.names[i.toSign]}, '
                  'the ${ForecastTexts.ordinal(Gochar.houseFrom(_moonSign, i.toSign))} from your Moon',
              favourable: Gochar.favourable(g, Gochar.houseFrom(_moonSign, i.toSign)),
            ),
      ];

  List<ForecastEvent> _lunationEvents(DateTime from, DateTime to) => [
        for (final l in Transits.lunations(ephemeris, from, to))
          ForecastEvent(
            at: l.at,
            text: '${l.kind == LunationKind.fullMoon ? 'Full moon' : 'New moon'} in '
                '${Rashi.names[Transits.signAt(ephemeris, Graha.moon, l.at)]}',
          ),
      ];

  List<ForecastEvent> _dashaEvents(DateTime from, DateTime to, {required bool withPratyantar}) {
    final out = <ForecastEvent>[];
    bool inside(DateTime t) => !t.isBefore(from) && t.isBefore(to);
    for (final m in natal.dasha.mahadashas) {
      if (inside(m.start)) {
        out.add(ForecastEvent(at: m.start, text: '${m.lord.label} mahadasha begins'));
      }
      if (m.end.isBefore(from) || !m.start.isBefore(to)) continue;
      for (final a in natal.dasha.antardashas(m)) {
        if (inside(a.start)) {
          out.add(ForecastEvent(at: a.start, text: '${a.lord.label} antardasha begins'));
        }
        if (!withPratyantar || a.end.isBefore(from) || !a.start.isBefore(to)) continue;
        for (final p in natal.dasha.pratyantars(a)) {
          if (inside(p.start)) {
            out.add(ForecastEvent(at: p.start, text: '${p.lord.label} pratyantar begins'));
          }
        }
      }
    }
    return out;
  }

  static List<ForecastEvent> _sorted(List<ForecastEvent> e) => e..sort((a, b) => a.at.compareTo(b.at));

  // ------------------------------------------------------------- periods

  PeriodForecast day(DateTime date) {
    final r = _dayRating(date);
    final from = _midnight(date), to = _midnight(date).add(const Duration(days: 1));
    final moon = _influence(Graha.moon, _noon(date));
    final summary = r.chandrashtama
        ? 'The Moon is in the 8th sign from your birth Moon (Chandrashtama). A day to go gently: '
            'avoid big decisions, rest more and keep plans simple.'
        : '${moon.text} The day\'s star is ${r.tara.label} tara: ${r.tara.meaning}.';
    return PeriodForecast(
      period: ForecastPeriod.day,
      firstDay: date,
      lastDay: date,
      rating: r.chandrashtama ? math.min(r.rating, 2) : r.rating,
      summary: summary,
      influences: [moon],
      events: _sorted([
        ..._ingressEvents([Graha.moon], from, to),
        ..._lunationEvents(from, to),
        ..._dashaEvents(from, to, withPratyantar: true),
      ]),
      dashaNote: _dashaNote(_noon(date)),
      tara: r.tara,
      chandrashtama: r.chandrashtama,
    );
  }

  PeriodForecast week(DateTime date) {
    final monday = date.subtract(Duration(days: date.weekday - 1));
    final days = [for (var i = 0; i < 7; i++) _dayRating(monday.add(Duration(days: i)))];
    final from = _midnight(monday), to = _midnight(monday).add(const Duration(days: 7));
    final mid = _noon(monday.add(const Duration(days: 3)));
    final influences = [for (final g in [Graha.sun, Graha.mars, Graha.mercury, Graha.venus]) _influence(g, mid)];
    final avg = days.map((d) => d.rating).reduce((a, b) => a + b) / 7;

    String names(Iterable<DayRating> ds) => ds.map((d) => ForecastTexts.weekday(d.date)).join(', ');
    final best = days.where((d) => d.rating >= 4);
    final care = days.where((d) => d.chandrashtama || d.rating <= 2);
    final summary = [
      if (best.isNotEmpty) 'Best days: ${names(best)}.',
      if (care.isNotEmpty) 'Go gently on ${names(care)}.',
      if (best.isEmpty && care.isEmpty) 'An even week without strong highs or lows.',
      influences.firstWhere((i) => i.graha == Graha.sun).text,
    ].join(' ');

    return PeriodForecast(
      period: ForecastPeriod.week,
      firstDay: monday,
      lastDay: monday.add(const Duration(days: 6)),
      rating: _clampRating(avg),
      summary: summary,
      influences: influences,
      events: _sorted([
        ..._ingressEvents([Graha.sun, Graha.mars, Graha.mercury, Graha.venus], from, to),
        ..._lunationEvents(from, to),
        ..._dashaEvents(from, to, withPratyantar: true),
      ]),
      dashaNote: _dashaNote(mid),
      days: days,
    );
  }

  PeriodForecast month(DateTime date) {
    final first = DateTime.utc(date.year, date.month, 1);
    final last = DateTime.utc(date.year, date.month + 1, 0);
    final from = _midnight(first), to = _midnight(last).add(const Duration(days: 1));
    final mid = _noon(DateTime.utc(date.year, date.month, 15));
    const weights = {Graha.sun: 1.0, Graha.mars: 1.0, Graha.mercury: 0.5, Graha.venus: 0.5};
    final influences = [for (final g in weights.keys) _influence(g, mid)];
    final score = influences.fold(0.0, (s, i) => s + (i.favourable ? 1 : -1) * weights[i.graha]!);
    return PeriodForecast(
      period: ForecastPeriod.month,
      firstDay: first,
      lastDay: last,
      rating: _rating(score, 3),
      summary: '${influences[0].text} ${influences[1].text}',
      influences: influences,
      events: _sorted([
        ..._ingressEvents(weights.keys.toList(), from, to),
        ..._lunationEvents(from, to),
        ..._dashaEvents(from, to, withPratyantar: false),
      ]),
      dashaNote: _dashaNote(mid),
    );
  }

  PeriodForecast year(DateTime date) {
    final first = DateTime.utc(date.year, 1, 1);
    final last = DateTime.utc(date.year, 12, 31);
    final from = _midnight(first), to = _midnight(last).add(const Duration(days: 1));
    final mid = _noon(DateTime.utc(date.year, 7, 1));
    final influences = [for (final g in [Graha.jupiter, Graha.saturn, Graha.rahu, Graha.ketu]) _influence(g, mid)];

    final satRel = (influences[1].sign - _moonSign + 12) % 12;
    final sadeSati = SadeSati.phaseOf(satRel) != null;
    double w(Influence i) => switch (i.graha) {
          Graha.jupiter || Graha.saturn => 1.5,
          Graha.rahu => 0.5,
          _ => 0.0, // Ketu is shown but moves with Rahu
        };
    var score = influences.fold(0.0, (s, i) => s + (i.favourable ? 1 : -1) * w(i));
    if (sadeSati) score -= 0.5;

    final sadeEvents = <ForecastEvent>[];
    for (final c in SadeSati.cycles(
      ephemeris: ephemeris,
      moonSign: _moonSign,
      from: first.subtract(const Duration(days: 365 * 10)),
      to: last.add(const Duration(days: 365 * 10)),
    )) {
      if (!c.start.isBefore(from) && c.start.isBefore(to)) {
        sadeEvents.add(ForecastEvent(at: c.start, text: 'Sade Sati begins', favourable: false));
      }
      if (!c.end.isBefore(from) && c.end.isBefore(to)) {
        sadeEvents.add(ForecastEvent(at: c.end, text: 'Sade Sati ends', favourable: true));
      }
    }

    return PeriodForecast(
      period: ForecastPeriod.year,
      firstDay: first,
      lastDay: last,
      rating: _rating(score, 4),
      summary: [
        influences[0].text,
        influences[1].text,
        if (sadeSati) 'Saturn\'s Sade Sati runs through the middle of this year: steady effort pays.',
      ].join(' '),
      influences: influences,
      events: _sorted([
        ..._ingressEvents([Graha.jupiter, Graha.saturn, Graha.rahu], from, to),
        ...sadeEvents,
        ..._dashaEvents(from, to, withPratyantar: false),
      ]),
      dashaNote: _dashaNote(mid),
    );
  }

  /// All four forecasts for the local date of [nowUtc].
  ForecastSet all(DateTime nowUtc) {
    final today = _localDate(nowUtc);
    return ForecastSet(
      day: day(today),
      week: week(today),
      month: month(today),
      year: year(today),
      utcOffset: utcOffset,
    );
  }
}

/// The words of the forecast. Calm by design: tendencies, not verdicts.
abstract final class ForecastTexts {
  static const ratingLabels = ['Go gently', 'Take care', 'Balanced', 'Favourable', 'Very favourable'];

  static const planetThemes = {
    Graha.sun: 'recognition, authority and confidence',
    Graha.moon: 'mood, feelings and daily comfort',
    Graha.mars: 'energy, drive and courage',
    Graha.mercury: 'communication, study and trade',
    Graha.jupiter: 'growth, wisdom and good fortune',
    Graha.venus: 'love, comfort and creativity',
    Graha.saturn: 'discipline, work and responsibility',
    Graha.rahu: 'ambition and new, unusual paths',
    Graha.ketu: 'detachment and inner focus',
  };

  /// What each house counted from the Moon governs.
  static const houseTopics = [
    'your health and outlook',
    'money, family and speech',
    'courage, effort and short trips',
    'home, peace of mind and mother',
    'children, creativity and studies',
    'work, health routines and competition',
    'partnerships and marriage',
    'sudden changes and hidden matters',
    'luck, teachers and long journeys',
    'career and reputation',
    'gains, friends and hopes',
    'expenses, rest and faraway places',
  ];

  static String ordinal(int n) => switch (n) {
        1 => '1st',
        2 => '2nd',
        3 => '3rd',
        _ => '${n}th',
      };

  static String influence(Graha g, int house, bool favourable) {
    final where = '${g.label} in the ${ordinal(house)} from your Moon';
    final topic = houseTopics[house - 1];
    final theme = planetThemes[g]!;
    return favourable
        ? '$where supports $topic. Make good use of $theme.'
        : '$where asks for patience with $topic. Handle matters of $theme steadily.';
  }

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static String weekday(DateTime d) => _weekdays[d.weekday - 1];
}
