import 'constants.dart';
import 'dignity.dart';
import 'kundli.dart';

enum ChartKind {
  rashi('Lagna (D1)', 'Birth chart'),
  navamsa('Navamsa (D9)', 'Marriage & dharma chart'),
  moon('Moon chart', 'Houses counted from the Moon');

  const ChartKind(this.label, this.description);
  final String label;
  final String description;
}

/// Status marks drawn next to a planet in a chart.
enum PlanetMark {
  retrograde('*', 'Retrograde'),
  combust('^', 'Combust'),
  vargottama('□', 'Vargottama'),
  exalted('↑', 'Exalted'),
  debilitated('↓', 'Debilitated');

  const PlanetMark(this.symbol, this.label);
  final String symbol;
  final String label;
}

/// One label in a chart box, e.g. "Su", "Me(R)" or "Asc".
class ChartItem {
  const ChartItem(
    this.text, {
    this.isAscendant = false,
    this.graha,
    this.degree,
    this.marks = const [],
  });

  /// Plain label, also used for accessibility: "Su", "Me(R)", "Asc".
  final String text;
  final bool isAscendant;

  /// The planet, or null for the ascendant.
  final Graha? graha;

  /// Degree within the sign of the chart shown (D9 degree in the Navamsa).
  final double? degree;
  final List<PlanetMark> marks;

  /// Short name drawn in the chart: "As", "Su", "Mo"...
  String get short => isAscendant ? 'As' : graha?.abbr ?? text;
}

/// What to draw in each sign of a chart.
class ChartContents {
  const ChartContents({
    required this.kind,
    required this.ascendantSign,
    required this.signs,
  });

  final ChartKind kind;

  /// Sign (0..11) shown as house 1 in the North Indian style and highlighted
  /// in the South Indian style.
  final int ascendantSign;

  /// For each sign 0..11, the items placed in it.
  final List<List<ChartItem>> signs;

  /// Sign (0..11) of house [house] (1..12).
  int signOfHouse(int house) => (ascendantSign + house - 1) % 12;

  List<ChartItem> itemsInHouse(int house) => signs[signOfHouse(house)];
}

abstract final class ChartBuilder {
  /// Builds the contents of [kind] for [k], or null when the chart needs a
  /// birth time that is unknown (D1 and D9 are Lagna based).
  static ChartContents? build(Kundli k, ChartKind kind) {
    final signs = List.generate(12, (_) => <ChartItem>[]);
    final int asc;
    switch (kind) {
      case ChartKind.rashi:
        if (k.lagnaSign == null) return null;
        asc = k.lagnaSign!;
        signs[asc].add(
          ChartItem('Asc', isAscendant: true, degree: k.lagnaDegreeInSign),
        );
        for (final p in k.planets) {
          signs[p.sign].add(_item(p, p.degreeInSign));
        }
      case ChartKind.navamsa:
        if (k.lagnaNavamsaSign == null) return null;
        asc = k.lagnaNavamsaSign!;
        signs[asc].add(
          ChartItem('Asc', isAscendant: true, degree: _d9(k.lagnaLongitude!)),
        );
        for (final p in k.planets) {
          signs[p.navamsaSign].add(_item(p, _d9(p.longitude)));
        }
      case ChartKind.moon:
        asc = k.moon.sign;
        for (final p in k.planets) {
          signs[p.sign].add(_item(p, p.degreeInSign));
        }
    }
    return ChartContents(kind: kind, ascendantSign: asc, signs: signs);
  }

  static ChartItem _item(PlanetPosition p, double degree) {
    final retro = p.retrograde && !p.graha.isNode;
    return ChartItem(
      retro ? '${p.graha.abbr}(R)' : p.graha.abbr,
      graha: p.graha,
      degree: degree,
      marks: [
        if (retro) PlanetMark.retrograde,
        if (p.combust) PlanetMark.combust,
        if (p.sign == p.navamsaSign) PlanetMark.vargottama,
        if (p.dignity == Dignity.exalted) PlanetMark.exalted,
        if (p.dignity == Dignity.debilitated) PlanetMark.debilitated,
      ],
    );
  }

  /// Degree within the navamsa sign: each 3°20' navamsa spans a whole sign.
  static double _d9(double longitude) => (longitude * 9) % 30;

  /// Kinds available for [k] (without a birth time only the Moon chart).
  static List<ChartKind> available(Kundli k) =>
      k.hasBirthTime ? ChartKind.values : const [ChartKind.moon];
}
