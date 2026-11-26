import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../astro/constants.dart';
import '../../astro/panchang.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/astro_visuals.dart';
import '../../core/utils/formatters.dart';
import '../../data/kundli_providers.dart';
import '../../data/models/birth_profile.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/empty_profile_prompt.dart';
import '../../widgets/profile_summary_card.dart';
import 'kundli_widgets.dart';

class BasicTab extends StatelessWidget {
  const BasicTab({super.key, required this.profile, required this.bundle});

  final BirthProfile profile;
  final KundliBundle bundle;

  @override
  Widget build(BuildContext context) {
    final k = bundle.kundli;
    final moon = k.moon;
    final lagna = k.lagnaSign;
    final pc = bundle.panchang;
    final av = bundle.avakhada;
    final off = bundle.utcOffset;

    final paksha = pc.tithiNumber == 15 || pc.tithiNumber == 30
        ? ''
        : '${pc.paksha == Paksha.shukla ? 'Shukla' : 'Krishna'} ';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (!k.hasBirthTime) ...[
          const NoticeCard(
            'Birth time is unknown, so the Lagna and houses are not shown. '
            'The Moon moves about 6.5 degrees in 12 hours, so nakshatra and dasha '
            'are only approximate.',
          ),
          const SizedBox(height: 14),
        ],
        CelestialCard(
          glow: true,
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (lagna != null)
                Expanded(
                  child: _Pillar(
                    badge: SignBadge(lagna, size: 50),
                    caption: 'Ascendant',
                    title: Rashi.vedicNames[lagna],
                    detail: AstroVisuals.element(lagna),
                  ),
                ),
              Expanded(
                child: _Pillar(
                  badge: SignBadge(moon.sign, size: 50),
                  caption: 'Moon sign',
                  title: Rashi.vedicNames[moon.sign],
                  detail: AstroVisuals.element(moon.sign),
                ),
              ),
              Expanded(
                child: _Pillar(
                  badge: PlanetBadge(moon.nakshatraLord, size: 50),
                  caption: 'Nakshatra',
                  title: moon.nakshatraName,
                  detail: 'Pada ${moon.pada}',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Basic details',
          glyph: '☸',
          child: InfoRows([
            if (lagna != null)
              (
                'Lagna (Ascendant)',
                '${Rashi.names[lagna]} ${Fmt.dms(k.lagnaDegreeInSign!)}'
                    ' - ${Nakshatra.names[k.lagnaNakshatra!]}',
              ),
            (
              'Rashi (Moon sign)',
              '${moon.signName} (${Rashi.vedicNames[moon.sign]})',
            ),
            ('Nakshatra', '${moon.nakshatraName}, pada ${moon.pada}'),
            ('Nakshatra lord', moon.nakshatraLord.label),
            ('Sun sign', k.sun.signName),
            ('Ayanamsa (Lahiri)', Fmt.dms(k.ayanamsa)),
          ]),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Birth Panchang',
          glyph: '☾',
          child: InfoRows([
            ('Tithi', '$paksha${pc.tithiName}'),
            ('Vara (weekday)', '${pc.varaName} (${pc.varaLord.vedicName})'),
            ('Nakshatra', '${pc.nakshatraName}, pada ${pc.pada}'),
            ('Yoga', pc.yogaName),
            ('Karana', pc.karanaName),
            if (pc.sunTimes.sunrise != null)
              ('Sunrise', Fmt.clock(pc.sunTimes.sunrise!, off)),
            if (pc.sunTimes.sunset != null)
              ('Sunset', Fmt.clock(pc.sunTimes.sunset!, off)),
          ]),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Avakhada',
          glyph: '✵',
          child: InfoRows([
            ('Varna', av.varna),
            ('Vashya', av.vashya),
            ('Yoni', av.yoni),
            ('Gana', av.gana),
            ('Nadi', av.nadi),
            ('Tatva', av.tatva),
            ('Rashi lord', av.rashiLord.label),
            ('Nakshatra lord', av.nakshatraLord.label),
          ]),
        ),
        const SizedBox(height: 16),
        const ComingSoonCard(
          icon: Icons.warning_amber_outlined,
          title: 'Doshas',
          subtitle: 'Manglik, Kaal Sarp, Sade Sati',
        ),
        const SizedBox(height: 16),
        ProfileSummaryCard(
          profile: profile,
          onEdit: () => context.push(Routes.editProfile(profile.id)),
        ),
      ],
    );
  }
}

class _Pillar extends StatelessWidget {
  const _Pillar({
    required this.badge,
    required this.caption,
    required this.title,
    required this.detail,
  });

  final Widget badge;
  final String caption;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Column(
      children: [
        badge,
        const SizedBox(height: 10),
        Text(
          caption.toUpperCase(),
          style: TextStyle(
            color: c.muted,
            fontSize: 10,
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyle(
            color: c.gold,
            fontFamily: AppTheme.serif,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(detail, style: TextStyle(color: c.muted, fontSize: 12)),
      ],
    );
  }
}
