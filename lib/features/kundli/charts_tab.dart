import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../astro/chart_layout.dart';
import '../../astro/constants.dart';
import '../../astro/kundli.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/astro_visuals.dart';
import '../../data/providers.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/charts/chart_painters.dart';
import '../../widgets/charts/chart_view.dart';
import '../../widgets/cosmic/cosmic.dart';
import 'kundli_widgets.dart';

class ChartsTab extends ConsumerStatefulWidget {
  const ChartsTab({super.key, required this.kundli});

  final Kundli kundli;

  @override
  ConsumerState<ChartsTab> createState() => _ChartsTabState();
}

class _ChartsTabState extends ConsumerState<ChartsTab> {
  ChartKind _kind = ChartKind.rashi;

  @override
  Widget build(BuildContext context) {
    final kinds = ChartBuilder.available(widget.kundli);
    final kind = kinds.contains(_kind) ? _kind : kinds.first;
    final contents = ChartBuilder.build(widget.kundli, kind)!;
    final style = ref.watch(settingsProvider.select((s) => s.chartStyle));
    final c = Celestial.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (!widget.kundli.hasBirthTime) ...[
          const NoticeCard(
            'Birth time unknown: only the Moon chart can be shown.',
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in kinds)
              ChoiceChip(
                label: Text(k.short),
                tooltip: k.label,
                selected: k == kind,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                  color: k == kind ? c.gold : c.text,
                  fontWeight: FontWeight.w700,
                ),
                side: BorderSide(color: k == kind ? c.gold : c.cardBorder),
                onSelected: (_) => setState(() => _kind = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SegmentedButton<ChartStyle>(
          showSelectedIcon: false,
          segments: [
            for (final s in ChartStyle.values)
              ButtonSegment(value: s, label: Text(s.label)),
          ],
          selected: {style},
          onSelectionChanged: (s) =>
              ref.read(settingsProvider.notifier).setChartStyle(s.first),
        ),
        const SizedBox(height: 16),
        CelestialCard(
          glow: true,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              ChartView(contents: contents, style: style),
              const SizedBox(height: 10),
              _MarkLegend(dark: c.isDark),
              const SizedBox(height: 10),
              Text(
                kind.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.gold,
                  fontFamily: AppTheme.serif,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                kind.description,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.text, fontSize: 13),
              ),
              if (kind.varga case final v? when v.lagnaMinutes <= 8) ...[
                const SizedBox(height: 6),
                Text(
                  'Needs an exact birth time: the Lagna of this chart changes '
                  'about every ${v.lagnaMinutes} minutes of birth time.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.muted, fontSize: 12, height: 1.35),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _DegreeCard(contents: contents),
        const SizedBox(height: 16),
        CelestialCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 10,
                children: [
                  for (final g in Graha.values)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlanetBadge(g, size: 24),
                        const SizedBox(width: 6),
                        Text(
                          g.abbr,
                          style: TextStyle(
                            color: AstroVisuals.planetColorOf(context, g),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          g.vedicName,
                          style: TextStyle(color: c.muted, fontSize: 12.5),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${style == ChartStyle.north ? 'Numbers show the sign (1 = Aries); houses run anti-clockwise from the top.' : 'Signs are fixed; the shaded box is the ascendant.'}',
                style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Colour key for the status marks drawn next to planets.
class _MarkLegend extends StatelessWidget {
  const _MarkLegend({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final m in PlanetMark.values)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: m.label),
                TextSpan(
                  text: ' ${m.symbol}',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ],
            ),
            style: TextStyle(
              color: ChartColors.markColorFor(m, dark: dark),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }
}

/// Exact degree, sign and status of the Lagna and every planet in the chart.
class _DegreeCard extends StatelessWidget {
  const _DegreeCard({required this.contents});

  final ChartContents contents;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final dark = c.isDark;
    final rows =
        <(int, ChartItem)>[
          for (var sign = 0; sign < 12; sign++)
            for (final item in contents.signs[sign])
              if (item.degree != null) (sign, item),
        ]..sort((a, b) {
          int order(ChartItem i) => i.isAscendant ? -1 : i.graha!.index;
          return order(a.$2).compareTo(order(b.$2));
        });

    return SectionCard(
      title: 'Degrees',
      glyph: '°',
      child: Column(
        children: [
          for (final (sign, item) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      item.short,
                      style: TextStyle(
                        color: ChartColors.of(context).itemColor(item),
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  Text(
                    AstroVisuals.signGlyph(sign),
                    style: TextStyle(
                      color: AstroVisuals.elementColor(sign, dark: dark),
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 92,
                    child: Text(
                      Rashi.names[sign],
                      style: TextStyle(color: c.text, fontSize: 13.5),
                    ),
                  ),
                  Text(
                    Fmt.dms(item.degree!),
                    style: TextStyle(
                      color: c.text,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (final m in item.marks)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: ChartColors.markColorFor(
                                m,
                                dark: dark,
                              ).withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: ChartColors.markColorFor(
                                  m,
                                  dark: dark,
                                ).withValues(alpha: 0.6),
                              ),
                            ),
                            child: Text(
                              '${m.symbol} ${m.label}',
                              style: TextStyle(
                                color: ChartColors.markColorFor(m, dark: dark),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (contents.kind.varga case final v? when v.parts > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Degrees within each ${v.name} sign.',
                style: TextStyle(color: c.muted, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
