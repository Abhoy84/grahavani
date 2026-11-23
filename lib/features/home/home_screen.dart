import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_info.dart';
import '../../core/router/app_router.dart';
import '../../data/providers.dart';
import '../../widgets/empty_profile_prompt.dart';
import '../../widgets/profile_summary_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppInfo.name)),
      body: profile == null
          ? const EmptyProfilePrompt()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Namaste, ${profile.name.split(' ').first}',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 16),
                ProfileSummaryCard(
                  profile: profile,
                  onEdit: () => context.push(Routes.editProfile(profile.id)),
                ),
                const SizedBox(height: 24),
                Text('Coming next', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                const ComingSoonCard(
                    icon: Icons.wb_sunny_outlined,
                    title: "Today's horoscope",
                    subtitle: 'Daily guidance from the Moon transit over your chart'),
                const SizedBox(height: 8),
                const ComingSoonCard(
                    icon: Icons.timeline_outlined,
                    title: 'Current Dasha',
                    subtitle: 'Your running Mahadasha and Antardasha'),
                const SizedBox(height: 8),
                const ComingSoonCard(
                    icon: Icons.chat_bubble_outline,
                    title: 'AI Astrologer',
                    subtitle: 'Ask anything about your chart'),
              ],
            ),
    );
  }
}
