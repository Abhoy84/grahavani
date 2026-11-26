import 'package:flutter/material.dart';

import '../../astro/dignity.dart';
import '../../astro/kundli.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/astro_visuals.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/cosmic/cosmic.dart';

class PlanetsTab extends StatelessWidget {
  const PlanetsTab({super.key, required this.kundli});

  final Kundli kundli;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final hasHouses = kundli.hasBirthTime;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Row(
          children: [
            Text('☉', style: TextStyle(color: c.gold, fontSize: 18)),
            const SizedBox(width: 10),
            Text(
              'Planet positions',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontSize: 19),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Navagraha in the sidereal zodiac (Lahiri ayanamsa)',
          style: TextStyle(color: c.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        for (final p in kundli.planets) ...[
          _PlanetCard(p: p, showHouse: hasHouses),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        Text(
          'Retrograde planets appear to move backwards. Combust planets are too close '
          'to the Sun. Exalted, own-sign and debilitated show the dignity of each '
          'planet in its sign. Rahu and Ketu always move backwards, so they are not '
          'marked retrograde. Positions use the mean node.',
          style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.45),
        ),
      ],
    );
  }
}

class _PlanetCard extends StatelessWidget {
  const _PlanetCard({required this.p, required this.showHouse});

  final PlanetPosition p;
  final bool showHouse;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final color = AstroVisuals.planetColorOf(context, p.graha);
    final dark = c.isDark;

    final tags = <(String, Color)>[
      if (p.retrograde && !p.graha.isNode)
        (
          'Retrograde',
          dark ? const Color(0xFFFFB74D) : const Color(0xFFE65100),
        ),
      if (p.combust)
        ('Combust', dark ? const Color(0xFFFF8A65) : const Color(0xFFBF360C)),
      if (p.sign == p.navamsaSign)
        (
          'Vargottama',
          dark ? const Color(0xFFF48FB1) : const Color(0xFFC2185B),
        ),
      ...switch (p.dignity) {
        Dignity.exalted => [
          ('Exalted', dark ? const Color(0xFF81C784) : const Color(0xFF2E7D32)),
        ],
        Dignity.debilitated => [
          (
            'Debilitated',
            dark ? const Color(0xFFE57373) : const Color(0xFFC62828),
          ),
        ],
        Dignity.own => [
          (
            'Own sign',
            dark ? const Color(0xFF90CAF9) : const Color(0xFF1565C0),
          ),
        ],
        _ => const <(String, Color)>[],
      },
    ];

    return CelestialCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      borderColor: color.withValues(alpha: 0.35),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlanetBadge(p.graha, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      p.graha.label,
                      style: TextStyle(
                        color: color,
                        fontFamily: AppTheme.serif,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      p.graha.vedicName,
                      style: TextStyle(color: c.muted, fontSize: 12.5),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      AstroVisuals.signGlyph(p.sign),
                      style: TextStyle(
                        color: AstroVisuals.elementColor(p.sign, dark: dark),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${p.signName}  ${Fmt.dms(p.degreeInSign)}',
                        style: TextStyle(
                          color: c.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${p.nakshatraName} ${p.pada}  ·  lord ${p.nakshatraLord.abbr}',
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in tags)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: t.$2.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: t.$2.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            t.$1,
                            style: TextStyle(
                              color: t.$2,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (showHouse && p.house != null)
            Column(
              children: [
                Text(
                  'House',
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${p.house}',
                  style: TextStyle(
                    color: c.gold,
                    fontFamily: AppTheme.serif,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
