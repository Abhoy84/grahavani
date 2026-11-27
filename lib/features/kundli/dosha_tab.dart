import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../astro/constants.dart';
import '../../astro/dosha.dart';
import '../../astro/kundli.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/kundli_providers.dart';
import 'kundli_widgets.dart';

/// Manglik, Kaal Sarp and Sade Sati, with plain-language explanations.
class DoshaTab extends ConsumerWidget {
  const DoshaTab({super.key, required this.kundli, required this.offset});

  final Kundli kundli;

  /// Clock offset used to show dates (the birth place's).
  final Duration offset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Celestial.of(context);
    final report = ref.watch(doshaProvider);

    return report.when(
      loading: () => Center(child: CircularProgressIndicator(color: c.gold)),
      error: (e, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [NoticeCard('Could not work out the doshas: $e')],
      ),
      data: (d) {
        if (d == null) return const SizedBox.shrink();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Text(
              'Doshas are traditional readings of planetary patterns. They describe '
              'tendencies, not fixed outcomes, and many people with them live full, '
              'happy lives. Traditions differ on the details.',
              style: TextStyle(color: c.muted, height: 1.45, fontSize: 13.5),
            ),
            if (!kundli.hasBirthTime) ...[
              const SizedBox(height: 14),
              const NoticeCard(
                'Birth time is unknown, so the Manglik check uses the Moon and Venus '
                'only, and the Kaal Sarp type cannot be named.',
              ),
            ],
            const SizedBox(height: 16),
            _ManglikCard(a: d.manglik),
            const SizedBox(height: 16),
            _KaalSarpCard(a: d.kaalSarp),
            const SizedBox(height: 16),
            _SadeSatiCard(r: d.sadeSati, moonSign: kundli.moon.sign, offset: offset),
          ],
        );
      },
    );
  }
}

// ----------------------------------------------------------------- Manglik

class _ManglikCard extends StatelessWidget {
  const _ManglikCard({required this.a});

  final ManglikAnalysis a;

  static String _levelWord(ManglikLevel l) => switch (l) {
        ManglikLevel.none => 'None',
        ManglikLevel.low => 'Low',
        ManglikLevel.medium => 'Medium',
        ManglikLevel.high => 'High',
      };

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final body = TextStyle(color: c.text, height: 1.5, fontSize: 14);

    final String headline;
    if (!a.present) {
      headline = 'Not Manglik';
    } else if (a.reduced) {
      headline = a.effectiveLevel == ManglikLevel.none
          ? 'Manglik, reduced to a mild trace'
          : 'Manglik: ${_levelWord(a.effectiveLevel).toLowerCase()}, reduced';
    } else {
      headline = 'Manglik: ${_levelWord(a.level).toLowerCase()}';
    }

    return SectionCard(
      title: 'Manglik dosha',
      glyph: '♂',
      trailing: _Pill(a.present ? (a.reduced ? 'Reduced' : 'Present') : 'Not present', a.present),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(headline, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          InfoRows([
            ('Mars sign', Rashi.names[a.marsSign]),
            for (final r in a.references)
              ('From ${r.label}', '${Fmt.ordinal(r.house)} house: ${r.manglik ? 'Manglik' : 'not Manglik'}'),
            if (!a.references.any((r) => r.from == 'Lagna')) ('From the Lagna', 'Needs the birth time'),
          ]),
          const SizedBox(height: 10),
          Text(
            'Mars in the 1st, 2nd, 4th, 7th, 8th or 12th house, counted from the '
            'Lagna, the Moon or Venus, is called Manglik. The more of the three agree, '
            'the stronger it is read.',
            style: body,
          ),
          if (a.reliefs.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Softening factors in this chart', style: _heading(c)),
            const SizedBox(height: 4),
            for (final r in a.reliefs) _Bullet(r),
          ],
          if (a.present) ...[
            const SizedBox(height: 12),
            Text('Good to know', style: _heading(c)),
            const SizedBox(height: 4),
            const _Bullet('When both partners are Manglik, the two balance each other (see Kundli Milan).'),
            const _Bullet('Many astrologers say the effect softens with maturity, often after about age 28.'),
            const _Bullet(
              'Customs people follow: reciting the Hanuman Chalisa on Tuesdays, charity such as '
              'donating red lentils, and patience in disagreements. These are traditions, not guarantees.',
            ),
          ],
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- Kaal Sarp

class _KaalSarpCard extends StatelessWidget {
  const _KaalSarpCard({required this.a});

  final KaalSarpAnalysis a;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final body = TextStyle(color: c.text, height: 1.5, fontSize: 14);

    final headline = switch (a.kind) {
      KaalSarpKind.none => 'No Kaal Sarp dosha',
      KaalSarpKind.full => a.typeName ?? 'Kaal Sarp dosha',
      KaalSarpKind.partial => 'Partial Kaal Sarp',
    };

    return SectionCard(
      title: 'Kaal Sarp dosha',
      glyph: '☊',
      trailing: _Pill(
        switch (a.kind) {
          KaalSarpKind.none => 'Not present',
          KaalSarpKind.partial => 'Partial',
          KaalSarpKind.full => 'Present',
        },
        a.present,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(headline, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (a.present)
            InfoRows([
              if (a.rahuHouse != null) ...[
                ('Rahu', '${Fmt.ordinal(a.rahuHouse!)} house'),
                ('Ketu', '${Fmt.ordinal((a.rahuHouse! + 5) % 12 + 1)} house'),
              ],
              (
                'Planets lie',
                a.forwardFromRahu ? 'From Rahu forward to Ketu' : 'From Ketu forward to Rahu',
              ),
              if (a.kind == KaalSarpKind.partial) ('Outside the axis', a.outside.map((g) => g.label).join(', ')),
            ]),
          if (a.present) const SizedBox(height: 10),
          Text(
            a.kind == KaalSarpKind.none
                ? 'The seven planets from the Sun to Saturn are not all on one side of the '
                    'Rahu-Ketu axis in this chart, so there is no Kaal Sarp dosha.'
                : 'Kaal Sarp means the seven planets from the Sun to Saturn all lie on one side of '
                    'the Rahu-Ketu axis. It is traditionally read as a life of effort, with progress '
                    'that can come in waves and often later in life. Its strength varies a great deal '
                    'between charts.',
            style: body,
          ),
          if (a.kind == KaalSarpKind.partial) ...[
            const SizedBox(height: 8),
            Text(
              'Only one planet is outside the axis, so many astrologers treat this as a weak form.',
              style: body,
            ),
          ],
          if (a.nearAxis.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${a.nearAxis.map((g) => g.label).join(', ')} '
              '${a.nearAxis.length == 1 ? 'is' : 'are'} within 3 degrees of Rahu or Ketu, so this '
              'reading is borderline and astrologers may judge it differently.',
              style: body.copyWith(color: c.muted),
            ),
          ],
          if (a.present) ...[
            const SizedBox(height: 12),
            Text('Good to know', style: _heading(c)),
            const SizedBox(height: 4),
            if (a.rahuHouse == null)
              const _Bullet('The type is named by the house Rahu is in, which needs the birth time.')
            else
              const _Bullet('The type is named by the house Rahu occupies; there are twelve types.'),
            const _Bullet(
              'Customs people follow: worship of Lord Shiva, chanting "Om Namah Shivaya", and '
              'feeding birds or serving others. These are traditions, not guarantees.',
            ),
          ],
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- Sade Sati

class _SadeSatiCard extends StatelessWidget {
  const _SadeSatiCard({required this.r, required this.moonSign, required this.offset});

  final SadeSatiReport r;
  final int moonSign;
  final Duration offset;

  String _d(DateTime t) => Fmt.utcDate(t, offset);

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final body = TextStyle(color: c.text, height: 1.5, fontSize: 14);
    final theme = Theme.of(context);

    final String headline;
    if (r.active) {
      headline = 'Sade Sati is running: ${r.phase!.label.toLowerCase()}';
    } else if (r.pausedInCycle) {
      headline = 'Sade Sati: Saturn has stepped back for now';
    } else {
      headline = 'Sade Sati is not running';
    }

    return SectionCard(
      title: 'Sade Sati',
      glyph: '♄',
      trailing: _Pill(r.active ? 'Running' : 'Not running', r.active),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(headline, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          InfoRows([
            ('Your Moon sign', Rashi.names[moonSign]),
            (
              'Saturn now',
              '${Rashi.names[r.saturnSign]}${r.saturnRetrograde ? ' (retrograde)' : ''}',
            ),
            if (r.active) ('Phase', '${r.phase!.label}: ${r.phase!.description}'),
            if (r.dhaiya != DhaiyaKind.none) ('Also running', r.dhaiya.label),
          ]),
          if (r.pausedInCycle) ...[
            const SizedBox(height: 8),
            Text(
              'Saturn is moving backwards over a sign boundary and will come back into the '
              'three signs. The period below is still the same Sade Sati.',
              style: body,
            ),
          ],
          if (r.current != null) ...[
            const SizedBox(height: 14),
            Text('This Sade Sati', style: _heading(c)),
            const SizedBox(height: 6),
            _CycleRows(cycle: r.current!, fmt: _d, moonSign: moonSign),
          ] else if (r.next != null) ...[
            const SizedBox(height: 14),
            Text('Your next Sade Sati', style: _heading(c)),
            const SizedBox(height: 6),
            _CycleRows(cycle: r.next!, fmt: _d, moonSign: moonSign),
          ],
          if (r.current != null && r.next != null) ...[
            const SizedBox(height: 14),
            Text('The one after', style: _heading(c)),
            const SizedBox(height: 6),
            _CycleRows(cycle: r.next!, fmt: _d, moonSign: moonSign),
          ],
          if (r.past.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Earlier in your life', style: _heading(c)),
            const SizedBox(height: 6),
            for (final p in r.past) _Bullet('${_d(p.start)} to ${_d(p.end)}'),
          ],
          const SizedBox(height: 14),
          Text(
            'Sade Sati is the roughly seven-and-a-half years when Saturn moves through the '
            'sign before your Moon sign, your Moon sign, and the sign after it. Saturn is the '
            'teacher of patience, discipline and responsibility, so these years are read as a '
            'time of testing and growth, often bringing lasting maturity. Experiences differ '
            'widely and depend on the whole chart.',
            style: body,
          ),
          const SizedBox(height: 10),
          Text(
            'Dates are when Saturn first enters each sign and when it finally leaves the last '
            'one. Saturn sometimes steps back over a boundary for a few months, so neighbouring '
            'phases can overlap briefly.',
            style: body.copyWith(color: c.muted, fontSize: 12.5),
          ),
          if (r.active) ...[
            const SizedBox(height: 12),
            Text('Good to know', style: _heading(c)),
            const SizedBox(height: 4),
            const _Bullet(
              'Customs people follow: helping the elderly and those in need, lighting a lamp on '
              'Saturdays, and steady discipline in work and health. These are traditions, not guarantees.',
            ),
          ],
        ],
      ),
    );
  }
}

class _CycleRows extends StatelessWidget {
  const _CycleRows({required this.cycle, required this.fmt, required this.moonSign});

  final SadeSatiCycle cycle;
  final String Function(DateTime) fmt;
  final int moonSign;

  @override
  Widget build(BuildContext context) {
    String sign(int offset) => Rashi.names[(moonSign + offset) % 12];
    return InfoRows([
      ('Rising: Saturn in ${sign(11)}', 'from ${fmt(cycle.start)}'),
      ('Peak: Saturn in ${sign(0)}', 'from ${fmt(cycle.peakStart)}'),
      ('Setting: Saturn in ${sign(1)}', 'from ${fmt(cycle.settingStart)}'),
      ('Ends', fmt(cycle.end)),
    ]);
  }
}

// ----------------------------------------------------------------- shared

TextStyle _heading(Celestial c) =>
    TextStyle(color: c.gold, fontWeight: FontWeight.w700, letterSpacing: 0.6, fontSize: 13);

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.highlight);

  final String text;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final color = highlight ? c.gold : c.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: highlight ? c.gold.withValues(alpha: 0.14) : null,
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.4),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('✦', style: TextStyle(color: c.gold, fontSize: 10)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: c.text, height: 1.45, fontSize: 13.5))),
        ],
      ),
    );
  }
}

/// A compact status summary for the Basic tab; tap to open the Doshas tab.
class DoshaSummaryCard extends ConsumerWidget {
  const DoshaSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Celestial.of(context);
    final d = ref.watch(doshaProvider).value;

    String manglik(ManglikAnalysis a) => !a.present
        ? 'Not present'
        : a.reduced
            ? 'Present, reduced'
            : 'Present (${a.level.name})';
    String kaalSarp(KaalSarpAnalysis a) => switch (a.kind) {
          KaalSarpKind.none => 'Not present',
          KaalSarpKind.partial => 'Partial',
          KaalSarpKind.full => 'Present',
        };
    String sade(SadeSatiReport r) => r.active
        ? 'Running (${r.phase!.label.split(' ').first.toLowerCase()})'
        : 'Not running';

    return SectionCard(
      title: 'Doshas',
      glyph: '☸',
      trailing: Icon(Icons.chevron_right, color: c.muted),
      child: InkWell(
        onTap: () => DefaultTabController.maybeOf(context)?.animateTo(4),
        child: d == null
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('Working it out...', style: TextStyle(color: c.muted)),
              )
            : InfoRows([
                ('Manglik', manglik(d.manglik)),
                ('Kaal Sarp', kaalSarp(d.kaalSarp)),
                ('Sade Sati', sade(d.sadeSati)),
              ]),
      ),
    );
  }
}
