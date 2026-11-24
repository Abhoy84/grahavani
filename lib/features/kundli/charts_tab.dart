import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../astro/chart_layout.dart';
import '../../astro/kundli.dart';
import '../../data/providers.dart';
import '../../widgets/charts/chart_view.dart';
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!widget.kundli.hasBirthTime) ...[
          const NoticeCard('Birth time unknown: only the Moon chart can be shown.'),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          children: [
            for (final k in kinds)
              ChoiceChip(
                label: Text(k.label),
                selected: k == kind,
                onSelected: (_) => setState(() => _kind = k),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SegmentedButton<ChartStyle>(
          showSelectedIcon: false,
          segments: [
            for (final s in ChartStyle.values) ButtonSegment(value: s, label: Text(s.label)),
          ],
          selected: {style},
          onSelectionChanged: (s) => ref.read(settingsProvider.notifier).setChartStyle(s.first),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                ChartView(contents: contents, style: style),
                const SizedBox(height: 8),
                Text(kind.description,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Su Sun, Mo Moon, Ma Mars, Me Mercury, Ju Jupiter, Ve Venus, Sa Saturn, '
          'Ra Rahu, Ke Ketu. (R) retrograde. '
          '${style == ChartStyle.north ? 'Numbers show the sign (1 = Aries); houses run anti-clockwise from the top.' : 'Signs are fixed; the shaded box is the ascendant.'}',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
