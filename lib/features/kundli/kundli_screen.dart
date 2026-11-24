import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../astro/constants.dart';
import '../../astro/dasha.dart';
import '../../astro/ephemeris/ephemeris.dart';
import '../../astro/kundli.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/formatters.dart';
import '../../data/geo/timezone_service.dart';
import '../../data/kundli_providers.dart';
import '../../data/providers.dart';
import '../../widgets/empty_profile_prompt.dart';
import '../../widgets/profile_summary_card.dart';

/// Kundli tab. Phase 2 shows calculated data as plain tables; the North and
/// South Indian chart drawings arrive in Phase 3.
class KundliScreen extends ConsumerWidget {
  const KundliScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final kundli = ref.watch(kundliProvider);

    return Scaffold(
      appBar: AppBar(title: Text(profile == null ? 'Kundli' : 'Kundli - ${profile.name}')),
      body: profile == null
          ? const EmptyProfilePrompt()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ProfileSummaryCard(
                  profile: profile,
                  onEdit: () => context.push(Routes.editProfile(profile.id)),
                ),
                const SizedBox(height: 16),
                kundli.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => _ErrorCard(
                    message: e is EphemerisRangeException
                        ? '${e.toString()} Please check the birth date.'
                        : 'Could not calculate the kundli: $e',
                  ),
                  data: (k) => k == null
                      ? const SizedBox.shrink()
                      : _KundliBody(
                          kundli: k,
                          offset: TimezoneService.resolveProfile(profile).offset,
                        ),
                ),
              ],
            ),
    );
  }
}

class _KundliBody extends StatelessWidget {
  const _KundliBody({required this.kundli, required this.offset});

  final Kundli kundli;
  final Duration offset;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!kundli.hasBirthTime) ...[
          const _NoticeCard(
            'Birth time is unknown, so the Lagna and houses are not shown. '
            'The Moon moves about 6.5 degrees in 12 hours, so nakshatra and dasha '
            'are only approximate.',
          ),
          const SizedBox(height: 12),
        ],
        _BasicCard(kundli: kundli),
        const SizedBox(height: 16),
        _PlanetsCard(kundli: kundli),
        const SizedBox(height: 16),
        _DashaCard(kundli: kundli, offset: offset),
        const SizedBox(height: 16),
        const ComingSoonCard(
            icon: Icons.grid_view,
            title: 'Birth charts',
            subtitle: 'Lagna (D1), Navamsa (D9) and Moon chart drawings'),
        const SizedBox(height: 8),
        const ComingSoonCard(
            icon: Icons.warning_amber_outlined,
            title: 'Doshas',
            subtitle: 'Manglik, Kaal Sarp, Sade Sati'),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _BasicCard extends StatelessWidget {
  const _BasicCard({required this.kundli});

  final Kundli kundli;

  @override
  Widget build(BuildContext context) {
    final moon = kundli.moon;
    final lagna = kundli.lagnaSign;
    final rows = <(String, String)>[
      if (lagna != null)
        (
          'Lagna (Ascendant)',
          '${Rashi.names[lagna]} ${Fmt.dms(kundli.lagnaDegreeInSign!)}'
              ' - ${Nakshatra.names[kundli.lagnaNakshatra!]}'
        ),
      ('Rashi (Moon sign)', '${moon.signName} (${Rashi.vedicNames[moon.sign]})'),
      ('Nakshatra', '${moon.nakshatraName}, pada ${moon.pada}'),
      ('Nakshatra lord', moon.nakshatraLord.label),
      ('Sun sign', kundli.sun.signName),
      ('Ayanamsa (Lahiri)', Fmt.dms(kundli.ayanamsa)),
    ];
    return _SectionCard(
      title: 'Basic details',
      child: Column(
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: Text(r.$1, style: _muted(context))),
                  Expanded(flex: 5, child: Text(r.$2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

TextStyle? _muted(BuildContext context) => Theme.of(context)
    .textTheme
    .bodyMedium
    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

class _PlanetsCard extends StatelessWidget {
  const _PlanetsCard({required this.kundli});

  final Kundli kundli;

  @override
  Widget build(BuildContext context) {
    final headStyle = Theme.of(context)
        .textTheme
        .labelMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final hasHouses = kundli.hasBirthTime;

    TableRow row(List<Widget> cells) => TableRow(
          children: [
            for (final c in cells) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: c),
          ],
        );

    return _SectionCard(
      title: 'Planet positions',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: MediaQuery.sizeOf(context).width - 64),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            columnWidths: const {0: FixedColumnWidth(78)},
            children: [
              row([
                Text('Planet', style: headStyle),
                Text('Sign', style: headStyle),
                Text('Degree', style: headStyle),
                Text('Nakshatra', style: headStyle),
                if (hasHouses) Text('House', style: headStyle),
                Text('', style: headStyle),
              ]),
              for (final p in kundli.planets)
                row([
                  Text(p.graha.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Padding(padding: const EdgeInsets.only(right: 14), child: Text(p.signName)),
                  Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: Text(Fmt.dms(p.degreeInSign))),
                  Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: Text('${p.nakshatraName} ${p.pada}'),
                  ),
                  if (hasHouses)
                    Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Text('${p.house}')),
                  Text([
                    if (p.retrograde && !p.graha.isNode) 'R',
                    if (p.combust) 'C',
                    if (p.dignity == null) '' else switch (p.dignity!.name) {
                      'exalted' => 'Ex',
                      'debilitated' => 'De',
                      'own' => 'Own',
                      _ => '',
                    },
                  ].where((s) => s.isNotEmpty).join(' ')),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashaCard extends StatelessWidget {
  const _DashaCard({required this.kundli, required this.offset});

  final Kundli kundli;
  final Duration offset;

  @override
  Widget build(BuildContext context) {
    final dasha = kundli.dasha;
    final now = DateTime.now().toUtc();
    final running = dasha.at(now);
    String range(DashaPeriod p) =>
        '${Fmt.utcDate(p.start, offset)} - ${Fmt.utcDate(p.end, offset)}';

    return _SectionCard(
      title: 'Vimshottari Dasha',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'At birth: ${dasha.balanceLord.label} dasha, '
            '${_years(dasha.balanceYearsAtBirth)} remaining',
            style: _muted(context),
          ),
          const SizedBox(height: 12),
          if (running != null) ...[
            Text('Running now', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            _runningRow('Mahadasha', running.maha, range(running.maha)),
            _runningRow('Antardasha', running.antar, range(running.antar)),
            _runningRow('Pratyantar', running.pratyantar, range(running.pratyantar)),
            const SizedBox(height: 12),
          ],
          Text('Mahadasha periods', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final m in dasha.mahadashas)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 78,
                    child: Text(m.lord.label,
                        style: TextStyle(
                            fontWeight: running?.maha.lord == m.lord && running!.maha.start == m.start
                                ? FontWeight.bold
                                : FontWeight.normal)),
                  ),
                  Expanded(
                    child: Text(
                      m.start.isBefore(kundli.birthUtc)
                          ? 'Birth - ${Fmt.utcDate(m.end, offset)}'
                          : range(m),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _runningRow(String label, DashaPeriod p, String range) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 88, child: Text(label)),
            SizedBox(width: 70, child: Text(p.lord.label, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(child: Text(range)),
          ],
        ),
      );

  /// 4.62 -> "4 years 7 months"
  static String _years(double y) {
    final months = (y * 12).round();
    final yy = months ~/ 12, mm = months % 12;
    return [
      if (yy > 0) '$yy year${yy == 1 ? '' : 's'}',
      if (mm > 0 || yy == 0) '$mm month${mm == 1 ? '' : 's'}',
    ].join(' ');
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: scheme.onTertiaryContainer),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: scheme.onTertiaryContainer))),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => _NoticeCard(message);
}
