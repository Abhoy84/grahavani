import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../astro/ephemeris/ephemeris.dart';
import '../../data/kundli_providers.dart';
import '../../data/providers.dart';
import '../../widgets/empty_profile_prompt.dart';
import 'basic_tab.dart';
import 'charts_tab.dart';
import 'dasha_tab.dart';
import 'kundli_widgets.dart';
import 'planets_tab.dart';

/// Kundli tab: Basic details, Charts, Planets and Dasha.
class KundliScreen extends ConsumerWidget {
  const KundliScreen({super.key});

  static const _tabs = ['Basic', 'Charts', 'Planets', 'Dasha'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final bundle = ref.watch(kundliProvider);

    if (profile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kundli')),
        body: const EmptyProfilePrompt(),
      );
    }

    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Kundli - ${profile.name}'),
          bottom: TabBar(tabs: [for (final t in _tabs) Tab(text: t)]),
        ),
        body: bundle.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              NoticeCard(e is EphemerisRangeException
                  ? '${e.toString()} Please check the birth date.'
                  : 'Could not calculate the kundli: $e'),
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
                  ],
                ),
        ),
      ),
    );
  }
}
