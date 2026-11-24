import 'kundli.dart';

enum ChartKind {
  rashi('Lagna (D1)', 'Birth chart'),
  navamsa('Navamsa (D9)', 'Marriage & dharma chart'),
  moon('Moon chart', 'Houses counted from the Moon');

  const ChartKind(this.label, this.description);
  final String label;
  final String description;
}

/// One label in a chart box, e.g. "Su", "Me (R)" or "Asc".
class ChartItem {
  const ChartItem(this.text, {this.isAscendant = false});

  final String text;
  final bool isAscendant;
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
        signs[asc].add(const ChartItem('Asc', isAscendant: true));
        for (final p in k.planets) {
          signs[p.sign].add(_item(p));
        }
      case ChartKind.navamsa:
        if (k.lagnaNavamsaSign == null) return null;
        asc = k.lagnaNavamsaSign!;
        signs[asc].add(const ChartItem('Asc', isAscendant: true));
        for (final p in k.planets) {
          signs[p.navamsaSign].add(_item(p));
        }
      case ChartKind.moon:
        asc = k.moon.sign;
        for (final p in k.planets) {
          signs[p.sign].add(_item(p));
        }
    }
    return ChartContents(kind: kind, ascendantSign: asc, signs: signs);
  }

  static ChartItem _item(PlanetPosition p) =>
      ChartItem(p.retrograde && !p.graha.isNode ? '${p.graha.abbr}(R)' : p.graha.abbr);

  /// Kinds available for [k] (without a birth time only the Moon chart).
  static List<ChartKind> available(Kundli k) =>
      k.hasBirthTime ? ChartKind.values : const [ChartKind.moon];
}
