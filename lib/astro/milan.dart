import 'avakhada.dart';
import 'constants.dart';
import 'kundli.dart';

/// One of the eight kootas of Ashtakoota matching.
class Koota {
  const Koota({
    required this.name,
    required this.area,
    required this.max,
    required this.score,
    required this.boy,
    required this.girl,
    required this.note,
  });

  final String name;

  /// What it describes, e.g. "Temperament".
  final String area;
  final double max;
  final double score;

  /// Each partner's attribute, e.g. "Deva" / "Rakshasa".
  final String boy;
  final String girl;
  final String note;
}

/// Mars placement check (Kuja / Manglik dosha).
class ManglikStatus {
  const ManglikStatus({
    required this.fromLagna,
    required this.fromMoon,
    this.marsHouseLagna,
    required this.marsHouseMoon,
  });

  /// Null when the birth time is unknown (no Lagna).
  final bool? fromLagna;
  final bool fromMoon;
  final int? marsHouseLagna;
  final int marsHouseMoon;

  /// Manglik if Mars is in a Manglik house from the Lagna (or, without a
  /// birth time, from the Moon).
  bool get isManglik => fromLagna ?? fromMoon;

  /// Manglik from only one of Lagna and Moon is often treated as mild.
  bool get mild => fromLagna != null && fromLagna != fromMoon;

  static const houses = {1, 2, 4, 7, 8, 12};

  factory ManglikStatus.of(Kundli k) {
    final mars = k.planet(Graha.mars);
    final fromMoon = k.houseFromMoon(mars);
    return ManglikStatus(
      fromLagna: mars.house == null ? null : houses.contains(mars.house),
      fromMoon: houses.contains(fromMoon),
      marsHouseLagna: mars.house,
      marsHouseMoon: fromMoon,
    );
  }
}

/// Ashtakoota (36 guna) Kundli Milan between a boy's and a girl's chart,
/// based on each Moon's rashi and nakshatra.
class MilanResult {
  const MilanResult({
    required this.kootas,
    required this.boyManglik,
    required this.girlManglik,
    required this.nadiDosha,
    required this.nadiCancelled,
    required this.bhakootDosha,
    required this.bhakootCancelled,
  });

  final List<Koota> kootas;
  final ManglikStatus boyManglik;
  final ManglikStatus girlManglik;
  final bool nadiDosha;
  final bool nadiCancelled;
  final bool bhakootDosha;
  final bool bhakootCancelled;

  double get total => kootas.fold(0, (s, k) => s + k.score);
  static const maxTotal = 36.0;

  /// Both Manglik or both not: Mars is balanced.
  bool get manglikMatched => boyManglik.isManglik == girlManglik.isManglik;

  MilanVerdict get verdict => total < 18
      ? MilanVerdict.notRecommended
      : total <= 24
      ? MilanVerdict.average
      : total <= 32
      ? MilanVerdict.good
      : MilanVerdict.excellent;

  factory MilanResult.of({required Kundli boy, required Kundli girl}) {
    final bm = boy.moon, gm = girl.moon;
    final ba = Avakhada.of(
      moonSign: bm.sign,
      moonDegreeInSign: bm.degreeInSign,
      nakshatra: bm.nakshatra,
    );
    final ga = Avakhada.of(
      moonSign: gm.sign,
      moonDegreeInSign: gm.degreeInSign,
      nakshatra: gm.nakshatra,
    );

    // 1. Varna: the boy's varna should be equal or higher.
    final varna = _varnaRank[ba.varna]! >= _varnaRank[ga.varna]! ? 1.0 : 0.0;

    // 2. Vashya.
    final vashya = _vashya[_vashyaIdx[ba.vashya]!][_vashyaIdx[ga.vashya]!];

    // 3. Tara: count nakshatras both ways; 3rd, 5th, 7th taras are bad.
    double taraFrom(int from, int to) {
      final count = (to - from + 27) % 27 + 1;
      return const {3, 5, 7}.contains(count % 9) ? 0 : 1.5;
    }

    final tara =
        taraFrom(gm.nakshatra, bm.nakshatra) +
        taraFrom(bm.nakshatra, gm.nakshatra);

    // 4. Yoni.
    final yoni = _yoniScore[_yoniIdx[ba.yoni]!][_yoniIdx[ga.yoni]!].toDouble();

    // 5. Graha Maitri: friendship of the Moon-sign lords.
    final maitri = _maitri(ba.rashiLord, ga.rashiLord);

    // 6. Gana.
    final gana = _gana[_ganaIdx[ba.gana]!][_ganaIdx[ga.gana]!].toDouble();

    // 7. Bhakoot: relative position of the Moon signs.
    final n = (bm.sign - gm.sign + 12) % 12 + 1;
    final badBhakoot = const {2, 12, 5, 9, 6, 8}.contains(n);
    final bhakoot = badBhakoot ? 0.0 : 7.0;
    final lordsFriendly =
        ba.rashiLord == ga.rashiLord ||
        (_relation(ba.rashiLord, ga.rashiLord) == 1 &&
            _relation(ga.rashiLord, ba.rashiLord) == 1);

    // 8. Nadi.
    final sameNadi = ba.nadi == ga.nadi;
    final nadi = sameNadi ? 0.0 : 8.0;
    // Common exceptions: same rashi with different nakshatras, or same
    // nakshatra in different rashis (or different padas).
    final nadiCancelled =
        sameNadi &&
        ((bm.sign == gm.sign && bm.nakshatra != gm.nakshatra) ||
            (bm.nakshatra == gm.nakshatra &&
                (bm.sign != gm.sign || bm.pada != gm.pada)));

    final kootas = [
      Koota(
        name: 'Varna',
        area: 'Work & ego',
        max: 1,
        score: varna,
        boy: ba.varna,
        girl: ga.varna,
        note: varna > 0
            ? 'Spiritual and working temperaments suit each other.'
            : 'Differing outlooks on duty and status.',
      ),
      Koota(
        name: 'Vashya',
        area: 'Mutual attraction',
        max: 2,
        score: vashya,
        boy: ba.vashya,
        girl: ga.vashya,
        note: vashya >= 1.5
            ? 'Natural attraction and influence on each other.'
            : vashya >= 1
            ? 'Moderate attraction.'
            : 'Little natural pull; needs effort.',
      ),
      Koota(
        name: 'Tara',
        area: 'Destiny & health',
        max: 3,
        score: tara,
        boy: Nakshatra.names[bm.nakshatra],
        girl: Nakshatra.names[gm.nakshatra],
        note: tara >= 3
            ? 'Birth stars support each other\'s well-being.'
            : tara > 0
            ? 'Birth stars are partly supportive.'
            : 'Birth stars are not supportive.',
      ),
      Koota(
        name: 'Yoni',
        area: 'Intimacy & nature',
        max: 4,
        score: yoni,
        boy: ba.yoni,
        girl: ga.yoni,
        note: yoni >= 3
            ? 'Strong physical and instinctive harmony.'
            : yoni >= 2
            ? 'Neutral instinctive nature.'
            : 'Instinctive natures clash.',
      ),
      Koota(
        name: 'Graha Maitri',
        area: 'Mental bond',
        max: 5,
        score: maitri,
        boy: ba.rashiLord.label,
        girl: ga.rashiLord.label,
        note: maitri >= 4
            ? 'Moon-sign lords are friends: easy understanding.'
            : maitri >= 3
            ? 'Neutral friendship of minds.'
            : 'Moon-sign lords disagree: different thinking.',
      ),
      Koota(
        name: 'Gana',
        area: 'Temperament',
        max: 6,
        score: gana,
        boy: ba.gana,
        girl: ga.gana,
        note: gana >= 5
            ? 'Temperaments are compatible.'
            : gana > 0
            ? 'Some difference in temperament.'
            : 'Temperaments clash (Gana dosha).',
      ),
      Koota(
        name: 'Bhakoot',
        area: 'Love & prosperity',
        max: 7,
        score: bhakoot,
        boy: Rashi.names[bm.sign],
        girl: Rashi.names[gm.sign],
        note: !badBhakoot
            ? 'Moon signs sit well with each other.'
            : lordsFriendly
            ? 'Bhakoot dosha, eased because the sign lords are friendly.'
            : 'Bhakoot dosha: Moon signs are ${n == 2 || n == 12
                  ? '2/12'
                  : n == 5 || n == 9
                  ? '5/9'
                  : '6/8'} apart.',
      ),
      Koota(
        name: 'Nadi',
        area: 'Health & progeny',
        max: 8,
        score: nadi,
        boy: ba.nadi,
        girl: ga.nadi,
        note: !sameNadi
            ? 'Different nadis: good for health and children.'
            : nadiCancelled
            ? 'Same nadi, but a classical exception cancels the dosha.'
            : 'Same nadi: Nadi dosha.',
      ),
    ];

    return MilanResult(
      kootas: kootas,
      boyManglik: ManglikStatus.of(boy),
      girlManglik: ManglikStatus.of(girl),
      nadiDosha: sameNadi,
      nadiCancelled: nadiCancelled,
      bhakootDosha: badBhakoot,
      bhakootCancelled: badBhakoot && lordsFriendly,
    );
  }

  static const _varnaRank = {
    'Brahmin': 4,
    'Kshatriya': 3,
    'Vaishya': 2,
    'Shudra': 1,
  };

  static const _vashyaIdx = {
    'Chatushpada': 0,
    'Manav': 1,
    'Jalchar': 2,
    'Vanchar': 3,
    'Keeta': 4,
  };

  /// Boy (row) x girl (column).
  static const _vashya = [
    [2.0, 1.0, 1.0, 0.5, 1.0],
    [1.0, 2.0, 0.5, 0.0, 1.0],
    [1.0, 0.5, 2.0, 1.0, 1.0],
    [0.5, 0.0, 1.0, 2.0, 0.0],
    [1.0, 1.0, 1.0, 0.0, 2.0],
  ];

  static const _yoniIdx = {
    'Horse': 0,
    'Elephant': 1,
    'Sheep': 2,
    'Serpent': 3,
    'Dog': 4,
    'Cat': 5,
    'Rat': 6,
    'Cow': 7,
    'Buffalo': 8,
    'Tiger': 9,
    'Deer': 10,
    'Monkey': 11,
    'Mongoose': 12,
    'Lion': 13,
  };

  /// Same yoni 4, friendly 3, neutral 2, unfriendly 1, sworn enemies 0.
  static const yoniScores = [
    [4, 2, 2, 3, 2, 2, 2, 1, 0, 1, 3, 3, 2, 1],
    [2, 4, 3, 3, 2, 2, 2, 2, 3, 1, 2, 3, 2, 0],
    [2, 3, 4, 2, 1, 2, 1, 3, 3, 1, 2, 0, 3, 1],
    [3, 3, 2, 4, 2, 1, 1, 1, 1, 2, 2, 2, 0, 2],
    [2, 2, 1, 2, 4, 2, 1, 2, 2, 1, 0, 2, 1, 1],
    [2, 2, 2, 1, 2, 4, 0, 2, 2, 1, 3, 3, 2, 1],
    [2, 2, 1, 1, 1, 0, 4, 2, 2, 2, 2, 2, 1, 2],
    [1, 2, 3, 1, 2, 2, 2, 4, 3, 0, 3, 2, 2, 1],
    [0, 3, 3, 1, 2, 2, 2, 3, 4, 1, 2, 2, 2, 1],
    [1, 1, 1, 2, 1, 1, 2, 0, 1, 4, 1, 1, 2, 1],
    [3, 2, 2, 2, 0, 3, 2, 3, 2, 1, 4, 2, 2, 1],
    [3, 3, 0, 2, 2, 3, 2, 2, 2, 1, 2, 4, 3, 2],
    [2, 2, 3, 0, 1, 2, 1, 2, 2, 2, 2, 3, 4, 2],
    [1, 0, 1, 2, 1, 1, 2, 1, 1, 1, 1, 2, 2, 4],
  ];
  static const _yoniScore = yoniScores;

  static const _ganaIdx = {'Deva': 0, 'Manushya': 1, 'Rakshasa': 2};

  /// Boy (row) x girl (column).
  static const _gana = [
    [6, 6, 1],
    [5, 6, 0],
    [1, 0, 6],
  ];

  /// Natural friendship: 1 friend, 0 neutral, -1 enemy.
  static int _relation(Graha a, Graha b) {
    if (a == b) return 1;
    const friends = {
      Graha.sun: {Graha.moon, Graha.mars, Graha.jupiter},
      Graha.moon: {Graha.sun, Graha.mercury},
      Graha.mars: {Graha.sun, Graha.moon, Graha.jupiter},
      Graha.mercury: {Graha.sun, Graha.venus},
      Graha.jupiter: {Graha.sun, Graha.moon, Graha.mars},
      Graha.venus: {Graha.mercury, Graha.saturn},
      Graha.saturn: {Graha.mercury, Graha.venus},
    };
    const enemies = {
      Graha.sun: {Graha.venus, Graha.saturn},
      Graha.moon: <Graha>{},
      Graha.mars: {Graha.mercury},
      Graha.mercury: {Graha.moon},
      Graha.jupiter: {Graha.mercury, Graha.venus},
      Graha.venus: {Graha.sun, Graha.moon},
      Graha.saturn: {Graha.sun, Graha.moon, Graha.mars},
    };
    if (friends[a]!.contains(b)) return 1;
    if (enemies[a]!.contains(b)) return -1;
    return 0;
  }

  /// 5 same lord or mutual friends, 4 friend+neutral, 3 both neutral,
  /// 1 friend+enemy, 0.5 neutral+enemy, 0 mutual enemies.
  static double _maitri(Graha a, Graha b) {
    if (a == b) return 5;
    final r = {_relation(a, b), _relation(b, a)};
    final sum = _relation(a, b) + _relation(b, a);
    if (sum == 2) return 5;
    if (sum == 1) return 4;
    if (sum == 0) return r.length == 1 ? 3 : 1;
    if (sum == -1) return 0.5;
    return 0;
  }
}

enum MilanVerdict {
  notRecommended(
    'Not recommended',
    'Below 18 gunas: traditionally not advised without remedies.',
  ),
  average(
    'Average match',
    '18 to 24 gunas: acceptable, with some areas needing care.',
  ),
  good('Good match', '25 to 32 gunas: a good and harmonious match.'),
  excellent('Excellent match', 'Above 32 gunas: an excellent match.');

  const MilanVerdict(this.label, this.description);
  final String label;
  final String description;
}
