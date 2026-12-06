import 'constants.dart';
import 'dignity.dart';
import 'divisional.dart';
import 'kundli.dart';

/// The charts shown: the Lagna chart, the Moon chart and the other 15
/// divisional charts in order.
enum ChartKind {
  rashi(Varga.d1),
  moon(null),
  hora(Varga.d2),
  drekkana(Varga.d3),
  chaturthamsa(Varga.d4),
  saptamsa(Varga.d7),
  navamsa(Varga.d9),
  dasamsa(Varga.d10),
  dwadasamsa(Varga.d12),
  shodasamsa(Varga.d16),
  vimsamsa(Varga.d20),
  chaturvimsamsa(Varga.d24),
  saptavimsamsa(Varga.d27),
  trimsamsa(Varga.d30),
  khavedamsa(Varga.d40),
  akshavedamsa(Varga.d45),
  shashtiamsa(Varga.d60);

  const ChartKind(this.varga);

  /// The divisional chart; null for the Moon chart.
  final Varga? varga;

  /// "D9", or "Moon".
  String get short => varga?.code ?? 'Moon';

  /// "Navamsa (D9)", "Lagna (D1)", "Moon chart".
  String get label => switch (varga) {
    null => 'Moon chart',
    Varga.d1 => 'Lagna (D1)',
    final v => '${v.name} (${v.code})',
  };

  String get description => varga?.meaning ?? 'Houses counted from the Moon';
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
  const ChartItem(this.text, {this.isAscendant = false, this.graha, this.degree, this.marks = const []});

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
  const ChartContents({required this.kind, required this.ascendantSign, required this.signs});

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
  /// birth time that is unknown (all but the Moon chart are Lagna based).
  static ChartContents? build(Kundli k, ChartKind kind) {
    final signs = List.generate(12, (_) => <ChartItem>[]);
    final int asc;
    final varga = kind.varga;
    if (varga == null) {
      asc = k.moon.sign;
      for (final p in k.planets) {
        signs[p.sign].add(_item(p, p.sign, p.degreeInSign));
      }
    } else if (varga == Varga.d1) {
      if (k.lagnaSign == null) return null;
      asc = k.lagnaSign!;
      signs[asc].add(ChartItem('Asc', isAscendant: true, degree: k.lagnaDegreeInSign));
      for (final p in k.planets) {
        signs[p.sign].add(_item(p, p.sign, p.degreeInSign));
      }
    } else {
      final lagna = k.lagnaLongitude;
      if (lagna == null) return null;
      asc = varga.signOf(lagna);
      signs[asc].add(ChartItem('Asc', isAscendant: true, degree: varga.degreeOf(lagna)));
      for (final p in k.planets) {
        final sign = varga.signOf(p.longitude);
        signs[sign].add(_item(p, sign, varga.degreeOf(p.longitude)));
      }
    }
    return ChartContents(kind: kind, ascendantSign: asc, signs: signs);
  }

  /// [p] placed in [sign] of the chart; exalted and debilitated follow that
  /// sign.
  static ChartItem _item(PlanetPosition p, int sign, double degree) {
    final retro = p.retrograde && !p.graha.isNode;
    final dignity = DignityTable.of(p.graha, sign);
    return ChartItem(
      retro ? '${p.graha.abbr}(R)' : p.graha.abbr,
      graha: p.graha,
      degree: degree,
      marks: [
        if (retro) PlanetMark.retrograde,
        if (p.combust) PlanetMark.combust,
        if (p.sign == p.navamsaSign) PlanetMark.vargottama,
        if (dignity == Dignity.exalted) PlanetMark.exalted,
        if (dignity == Dignity.debilitated) PlanetMark.debilitated,
      ],
    );
  }

  /// Kinds available for [k] (without a birth time only the Moon chart).
  static List<ChartKind> available(Kundli k) => k.hasBirthTime ? ChartKind.values : const [ChartKind.moon];
}
