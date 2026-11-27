import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../astro/ephemeris/ephemeris.dart';
import '../../core/theme/app_theme.dart';
import '../../data/kundli_providers.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/empty_profile_prompt.dart';
import 'basic_tab.dart';
import 'charts_tab.dart';
import 'dasha_tab.dart';
import 'dosha_tab.dart';
import 'kundli_widgets.dart';
import 'planets_tab.dart';

/// Kundli tab: Basic details, Charts, Planets, Dasha and Doshas.
class KundliScreen extends ConsumerWidget {
  const KundliScreen({super.key});

  static const _tabs = ['Basic', 'Charts', 'Planets', 'Dasha', 'Doshas'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final bundle = ref.watch(kundliProvider);
    final c = Celestial.of(context);

    if (profile == null) {
      return CosmicScaffold(
        appBar: AppBar(title: const Text('Janma Kundli')),
        body: const EmptyProfilePrompt(),
      );
    }

    return DefaultTabController(
      length: _tabs.length,
      child: CosmicScaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'JANMA KUNDLI',
                style: TextStyle(
                  color: c.gold,
                  fontSize: 11,
                  letterSpacing: 2.6,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(profile.name, overflow: TextOverflow.ellipsis),
            ],
          ),
          bottom: TabBar(tabs: [for (final t in _tabs) Tab(text: t)]),
        ),
        body: bundle.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: c.gold)),
          error: (e, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              NoticeCard(
                e is EphemerisRangeException
                    ? '${e.toString()} Please check the birth date.'
                    : 'Could not calculate the kundli: $e',
              ),
            ],
          ),
          data: (b) => b == null
              ? const SizedBox.shrink()
              : TabBarView(
                  children: [
                    BasicTab(profile: profile, bundle: b),
                    ChartsTab(kundli: b.kundli),
                    PlanetsTab(kundli: b.kundli),
                    DashaTab(kundli: b.kundli, offset: b.utcOffset),
                    DoshaTab(kundli: b.kundli, offset: b.utcOffset),
                  ],
                ),
        ),
      ),
    );
  }
}
