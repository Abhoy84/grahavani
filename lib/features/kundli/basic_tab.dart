import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../astro/constants.dart';
import '../../astro/panchang.dart';
import '../../core/router/app_router.dart';
import '../../core/utils/formatters.dart';
import '../../data/kundli_providers.dart';
import '../../data/models/birth_profile.dart';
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
      padding: const EdgeInsets.all(16),
      children: [
        ProfileSummaryCard(
          profile: profile,
          onEdit: () => context.push(Routes.editProfile(profile.id)),
        ),
        const SizedBox(height: 16),
        if (!k.hasBirthTime) ...[
          const NoticeCard(
            'Birth time is unknown, so the Lagna and houses are not shown. '
            'The Moon moves about 6.5 degrees in 12 hours, so nakshatra and dasha '
            'are only approximate.',
          ),
          const SizedBox(height: 12),
        ],
        SectionCard(
          title: 'Basic details',
          child: InfoRows([
            if (lagna != null)
              (
                'Lagna (Ascendant)',
                '${Rashi.names[lagna]} ${Fmt.dms(k.lagnaDegreeInSign!)}'
                    ' - ${Nakshatra.names[k.lagnaNakshatra!]}'
              ),
            ('Rashi (Moon sign)', '${moon.signName} (${Rashi.vedicNames[moon.sign]})'),
            ('Nakshatra', '${moon.nakshatraName}, pada ${moon.pada}'),
            ('Nakshatra lord', moon.nakshatraLord.label),
            ('Sun sign', k.sun.signName),
            ('Ayanamsa (Lahiri)', Fmt.dms(k.ayanamsa)),
          ]),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Birth Panchang',
          child: InfoRows([
            ('Tithi', '$paksha${pc.tithiName}'),
            ('Vara (weekday)', '${pc.varaName} (${pc.varaLord.vedicName})'),
            ('Nakshatra', '${pc.nakshatraName}, pada ${pc.pada}'),
            ('Yoga', pc.yogaName),
            ('Karana', pc.karanaName),
            if (pc.sunTimes.sunrise != null)
              ('Sunrise', Fmt.clock(pc.sunTimes.sunrise!, off)),
            if (pc.sunTimes.sunset != null) ('Sunset', Fmt.clock(pc.sunTimes.sunset!, off)),
          ]),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Avakhada',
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
            subtitle: 'Manglik, Kaal Sarp, Sade Sati'),
      ],
    );
  }
}
