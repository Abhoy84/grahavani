import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/birth_profile.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/empty_profile_prompt.dart';
import '../../widgets/profile_summary_card.dart';

class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider);
    final active = ref.watch(activeProfileProvider);

    final c = Celestial.of(context);
    return CosmicScaffold(
      appBar: AppBar(title: const Text('Saved Kundlis')),
      floatingActionButton: profiles.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push(Routes.newProfile),
              icon: const Icon(Icons.add),
              label: const Text('New'),
            ),
      body: profiles.isEmpty
          ? const EmptyProfilePrompt(message: 'No saved kundlis yet.')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: profiles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final p = profiles[i];
                final isActive = p.id == active?.id;
                return CelestialCard(
                  glow: isActive,
                  borderColor: isActive ? c.gold : null,
                  padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                  onTap: () {
                    ref.read(activeProfileIdProvider.notifier).select(p.id);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text('Showing kundli of ${p.name}')),
                      );
                  },
                  child: Row(
                    children: [
                      ProfileAvatar(name: p.name, size: 48, active: isActive),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.text,
                                fontFamily: AppTheme.serif,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${Fmt.birthLine(p)}\n${p.place.name}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.muted,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: c.gold.withValues(alpha: 0.16),
                            border: Border.all(color: c.gold),
                          ),
                          child: Text(
                            'Active',
                            style: TextStyle(
                              color: c.gold,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      PopupMenuButton<String>(
                        iconColor: c.muted,
                        onSelected: (v) => v == 'edit'
                            ? context.push(Routes.editProfile(p.id))
                            : _confirmDelete(context, ref, p),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    BirthProfile p,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: const Text(
          'This kundli and its chat history will be removed from this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(profilesProvider.notifier).delete(p.id);
  }
}
