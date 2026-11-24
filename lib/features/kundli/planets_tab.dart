import 'package:flutter/material.dart';

import '../../astro/dignity.dart';
import '../../astro/kundli.dart';
import '../../core/utils/formatters.dart';
import 'kundli_widgets.dart';

class PlanetsTab extends StatelessWidget {
  const PlanetsTab({super.key, required this.kundli});

  final Kundli kundli;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final head = Theme.of(context)
        .textTheme
        .labelMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final hasHouses = kundli.hasBirthTime;

    Widget cell(Widget w) =>
        Padding(padding: const EdgeInsets.only(right: 14, top: 6, bottom: 6), child: w);

    TableRow row(List<Widget> cells) => TableRow(children: [for (final c in cells) cell(c)]);

    String flags(PlanetPosition p) => [
          if (p.retrograde && !p.graha.isNode) 'R',
          if (p.combust) 'C',
          switch (p.dignity) {
            Dignity.exalted => 'Ex',
            Dignity.debilitated => 'De',
            Dignity.own => 'Own',
            _ => '',
          },
        ].where((s) => s.isNotEmpty).join(' ');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: 'Planet positions',
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              children: [
                row([
                  Text('Planet', style: head),
                  Text('Sign', style: head),
                  Text('Degree', style: head),
                  Text('Nakshatra', style: head),
                  if (hasHouses) Text('House', style: head),
                  Text('Status', style: head),
                ]),
                for (final p in kundli.planets)
                  row([
                    Text(p.graha.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(p.signName),
                    Text(Fmt.dms(p.degreeInSign)),
                    Text('${p.nakshatraName} ${p.pada}'),
                    if (hasHouses) Text('${p.house}'),
                    Text(flags(p)),
                  ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'R retrograde, C combust (too close to the Sun), Ex exalted, De debilitated, '
          'Own in its own sign. Rahu and Ketu always move backwards, so they are not marked R. '
          'Positions are sidereal (Lahiri ayanamsa) with the mean node.',
          style: muted,
        ),
      ],
    );
  }
}
