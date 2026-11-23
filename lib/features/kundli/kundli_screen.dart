import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/providers.dart';
import '../../widgets/empty_profile_prompt.dart';
import '../../widgets/profile_summary_card.dart';

/// Kundli tab. Phase 1 shows the birth data; charts arrive in Phases 2-3.
class KundliScreen extends ConsumerWidget {
  const KundliScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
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
                const ComingSoonCard(
                    icon: Icons.grid_view,
                    title: 'Birth charts',
                    subtitle: 'Lagna (D1), Navamsa (D9) and Moon chart'),
                const SizedBox(height: 8),
                const ComingSoonCard(
                    icon: Icons.public,
                    title: 'Planet positions',
                    subtitle: 'Sign, degree, nakshatra, house, retrograde'),
                const SizedBox(height: 8),
                const ComingSoonCard(
                    icon: Icons.timeline,
                    title: 'Vimshottari Dasha',
                    subtitle: 'Maha, Antar and Pratyantar periods'),
                const SizedBox(height: 8),
                const ComingSoonCard(
                    icon: Icons.warning_amber_outlined,
                    title: 'Doshas',
                    subtitle: 'Manglik, Kaal Sarp, Sade Sati'),
              ],
            ),
    );
  }
}
