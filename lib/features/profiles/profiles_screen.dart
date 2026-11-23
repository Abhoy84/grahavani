import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/birth_profile.dart';
import '../../data/providers.dart';
import '../../widgets/empty_profile_prompt.dart';

class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider);
    final active = ref.watch(activeProfileProvider);

    return Scaffold(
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
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final p = profiles[i];
                final isActive = p.id == active?.id;
                return Card(
                  shape: isActive
                      ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                              color: Theme.of(context).colorScheme.secondary, width: 1.5))
                      : null,
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                    leading: CircleAvatar(
                      child: Text(p.name.isEmpty ? '?' : p.name.characters.first.toUpperCase()),
                    ),
                    title: Text(p.name),
                    subtitle: Text('${Fmt.birthLine(p)}\n${p.place.name}',
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    isThreeLine: true,
                    onTap: () {
                      ref.read(activeProfileIdProvider.notifier).select(p.id);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text('Showing kundli of ${p.name}')));
                    },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isActive)
                          Icon(Icons.check_circle,
                              color: Theme.of(context).colorScheme.secondary),
                        PopupMenuButton<String>(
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
                  ),
                );
              },
            ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, BirthProfile p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: const Text('This kundli and its chat history will be removed from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await ref.read(profilesProvider.notifier).delete(p.id);
  }
}
