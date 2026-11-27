import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../astro/constants.dart';
import '../../astro/dasha.dart';
import '../../astro/panchang.dart';
import '../../core/constants/app_info.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/astro_visuals.dart';
import '../../core/utils/formatters.dart';
import '../../data/kundli_providers.dart';
import '../../data/models/birth_profile.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/empty_profile_prompt.dart';
import '../../widgets/profile_summary_card.dart';
import '../account/sign_in_prompt.dart';
import 'forecast_section.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    return CosmicScaffold(
      appBar: AppBar(title: const BrandTitle()),
      body: profile == null
          ? const EmptyProfilePrompt()
          : _HomeBody(profile: profile),
    );
  }
}

/// "✺ Grahavani" in gold serif.
class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('✺', style: TextStyle(color: c.gold, fontSize: 22)),
        const SizedBox(width: 10),
        Text(
          AppInfo.name,
          style: TextStyle(
            fontFamily: AppTheme.serif,
            color: c.gold,
            fontSize: 22,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.6,
          ),
        ),
      ],
    );
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.profile});

  final BirthProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Celestial.of(context);
    final bundle = ref.watch(kundliProvider).value;
    final today = ref.watch(todaySkyProvider).value;
    final k = bundle?.kundli;
    final theme = Theme.of(context);

    // A plain scroll view: the page is short, and every card stays built.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Namaste, ${profile.name.split(' ').first}',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('EEEE, d MMMM y').format(DateTime.now()),
            style: TextStyle(color: c.muted, letterSpacing: 0.4),
          ),
          const SizedBox(height: 16),
          const SignInPromptCard(),

          // Natal wheel with the big three.
          CelestialCard(
            glow: true,
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
            onTap: () => context.go(Routes.kundli),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ZodiacWheel(
                    planets: [
                      if (k != null)
                        for (final p in k.planets)
                          WheelPlanet(
                            p.graha,
                            p.longitude,
                            retrograde: p.retrograde && !p.graha.isNode,
                          ),
                    ],
                    ascendant: k?.lagnaLongitude,
                    highlightSign: k?.lagnaSign ?? k?.moon.sign,
                  ),
                ),
                const SizedBox(height: 16),
                if (k == null)
                  Text(
                    bundle == null ? 'Reading the stars...' : '',
                    style: TextStyle(color: c.muted),
                  )
                else
                  Row(
                    children: [
                      if (k.lagnaSign != null)
                        Expanded(
                          child: _BigThree(label: 'Lagna', sign: k.lagnaSign!),
                        ),
                      Expanded(
                        child: _BigThree(label: 'Moon', sign: k.moon.sign),
                      ),
                      Expanded(
                        child: _BigThree(label: 'Sun', sign: k.sun.sign),
                      ),
                    ],
                  ),
                if (k != null) ...[
                  const SizedBox(height: 14),
                  const GoldRule(),
                  const SizedBox(height: 10),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Janma Nakshatra  ',
                          style: TextStyle(color: c.muted, fontSize: 13),
                        ),
                        TextSpan(
                          text: '${k.moon.nakshatraName} · Pada ${k.moon.pada}',
                          style: TextStyle(
                            color: c.gold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),

          if (bundle != null) ...[
            const ForecastSection(),
            const SizedBox(height: 22),
          ],

          if (bundle != null) ...[
            GoldCaption(
              'Running Dasha',
              trailing: _LinkText('Timeline', () => context.go(Routes.kundli)),
            ),
            _DashaCard(
              running: bundle.kundli.dasha.at(DateTime.now().toUtc()),
              offset: bundle.utcOffset,
            ),
            const SizedBox(height: 22),
          ],

          if (today != null && k != null) ...[
            GoldCaption(
              "Today's Panchang",
              trailing: _LinkText(
                'Full panchang',
                () => context.push(Routes.panchang),
              ),
            ),
            _TodayCard(today: today, natalMoonSign: k.moon.sign),
            const SizedBox(height: 22),
          ],

          const GoldCaption('Explore'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              _ExploreTile(
                glyph: '☸',
                title: 'Janma Kundli',
                subtitle: 'Charts, planets, dasha',
                onTap: () => context.go(Routes.kundli),
              ),
              _ExploreTile(
                glyph: '✧',
                title: 'Jyotish Guru',
                subtitle: 'Ask your chart',
                onTap: () => context.go(Routes.chat),
              ),
              _ExploreTile(
                glyph: '♥',
                title: 'Kundli Milan',
                subtitle: '36 guna matching',
                onTap: () => context.push(Routes.milan),
              ),
              _ExploreTile(
                glyph: '☾',
                title: 'Panchang',
                subtitle: 'Muhurta, Choghadiya',
                onTap: () => context.push(Routes.panchang),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const GoldCaption('Birth details'),
          ProfileSummaryCard(
            profile: profile,
            onEdit: () => context.push(Routes.editProfile(profile.id)),
          ),
        ],
      ),
    );
  }
}

class _LinkText extends StatelessWidget {
  const _LinkText(this.text, this.onTap);

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          '$text ›',
          style: TextStyle(
            color: c.gold,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _BigThree extends StatelessWidget {
  const _BigThree({required this.label, required this.sign});

  final String label;
  final int sign;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Column(
      children: [
        SignBadge(sign, size: 46),
        const SizedBox(height: 8),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: c.muted,
            fontSize: 10.5,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          Rashi.vedicNames[sign],
          style: TextStyle(
            color: c.text,
            fontFamily: AppTheme.serif,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(Rashi.names[sign], style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}

class _DashaCard extends StatelessWidget {
  const _DashaCard({required this.running, required this.offset});

  final RunningDasha? running;
  final Duration offset;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final r = running;
    if (r == null) {
      return const CelestialCard(
        child: Text('The 120-year Vimshottari cycle has ended.'),
      );
    }
    final now = DateTime.now().toUtc();

    Widget level(String name, DashaPeriod p, {bool big = false}) {
      final total = p.end.difference(p.start).inSeconds;
      final done = now.difference(p.start).inSeconds;
      final frac = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
      final color = AstroVisuals.planetColorOf(context, p.lord);
      return Row(
        children: [
          PlanetBadge(p.lord, size: big ? 50 : 38),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: p.lord.label,
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w700,
                                fontFamily: AppTheme.serif,
                                fontSize: big ? 19 : 15.5,
                              ),
                            ),
                            TextSpan(
                              text: '  $name',
                              style: TextStyle(
                                color: c.muted,
                                fontSize: big ? 13 : 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      '${(frac * 100).round()}%',
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: big ? 6 : 4,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.15),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'until ${Fmt.utcDate(p.end, offset)}',
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return CelestialCard(
      child: Column(
        children: [
          level('Mahadasha', r.maha, big: true),
          const SizedBox(height: 14),
          level('Antardasha', r.antar),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.today, required this.natalMoonSign});

  final TodaySky today;
  final int natalMoonSign;

  static String _ordinal(int n) => switch (n) {
    1 => '1st',
    2 => '2nd',
    3 => '3rd',
    _ => '${n}th',
  };

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final pc = today.panchang;
    final k = today.kundli;
    final moon = k.moon;
    final fromMoon = (moon.sign - natalMoonSign + 12) % 12 + 1;
    final satFromMoon = (k.planet(Graha.saturn).sign - natalMoonSign + 12) % 12;
    final sadeSati = switch (satFromMoon) {
      11 => 'Rising phase',
      0 => 'Peak phase',
      1 => 'Setting phase',
      _ => null,
    };
    final paksha = pc.tithiNumber == 15 || pc.tithiNumber == 30
        ? ''
        : pc.paksha == Paksha.shukla
        ? 'Shukla '
        : 'Krishna ';

    Widget cell(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: c.muted,
            fontSize: 10,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: c.text,
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
          ),
        ),
      ],
    );

    return CelestialCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                pc.paksha == Paksha.shukla ? '◐' : '◑',
                style: TextStyle(color: c.gold, fontSize: 30),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$paksha${pc.tithiName}',
                      style: TextStyle(
                        color: c.gold,
                        fontFamily: AppTheme.serif,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${pc.varaName} · ruled by ${pc.varaLord.vedicName}',
                      style: TextStyle(color: c.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: cell('Nakshatra', '${pc.nakshatraName} ${pc.pada}'),
              ),
              Expanded(child: cell('Yoga', pc.yogaName)),
              Expanded(child: cell('Karana', pc.karanaName)),
            ],
          ),
          if (pc.sunTimes.sunrise != null && pc.sunTimes.sunset != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: cell(
                    '☀ Sunrise',
                    Fmt.clock(pc.sunTimes.sunrise!, today.utcOffset),
                  ),
                ),
                Expanded(
                  child: cell(
                    '☽ Sunset',
                    Fmt.clock(pc.sunTimes.sunset!, today.utcOffset),
                  ),
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const GoldRule(fade: true),
          const SizedBox(height: 12),
          Row(
            children: [
              SignBadge(moon.sign, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Moon transits ${Rashi.vedicNames[moon.sign]}, the '
                  '${_ordinal(fromMoon)} house from your Moon sign.',
                  style: TextStyle(color: c.text, fontSize: 13.5, height: 1.35),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const PlanetBadge(Graha.saturn, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  sadeSati == null
                      ? 'Sade Sati is not active: Saturn is away from your Moon sign.'
                      : 'Sade Sati is active ($sadeSati): Saturn transits '
                            '${Rashi.vedicNames[k.planet(Graha.saturn).sign]}.',
                  style: TextStyle(color: c.text, fontSize: 13.5, height: 1.35),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Calculated for ${today.placeName}',
            style: TextStyle(color: c.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _ExploreTile extends StatelessWidget {
  const _ExploreTile({
    required this.glyph,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String glyph;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return CelestialCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(glyph, style: TextStyle(color: c.gold, fontSize: 26, height: 1)),
          const Spacer(),
          Text(
            title,
            style: TextStyle(
              color: c.text,
              fontFamily: AppTheme.serif,
              fontWeight: FontWeight.w600,
              fontSize: 15.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
