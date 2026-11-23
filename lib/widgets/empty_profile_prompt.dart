import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';

/// Shown on tabs that need a birth profile when none exists yet.
class EmptyProfilePrompt extends StatelessWidget {
  const EmptyProfilePrompt({super.key, this.message = 'Add your birth details to see your Kundli.'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: 56, color: Theme.of(context).colorScheme.secondary),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => context.push(Routes.newProfile),
              icon: const Icon(Icons.add),
              label: const Text('Add birth details'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Placeholder card for features arriving in later phases.
class ComingSoonCard extends StatelessWidget {
  const ComingSoonCard({super.key, required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: scheme.secondaryContainer,
          child: Icon(icon, color: scheme.onSecondaryContainer),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Chip(
          label: const Text('Soon'),
          visualDensity: VisualDensity.compact,
          side: BorderSide(color: scheme.secondary),
        ),
      ),
    );
  }
}
