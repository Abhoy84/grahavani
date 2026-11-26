import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart';
import '../core/theme/app_theme.dart';
import 'cosmic/cosmic.dart';

/// Shown on tabs that need a birth profile when none exists yet.
class EmptyProfilePrompt extends StatelessWidget {
  const EmptyProfilePrompt({
    super.key,
    this.message = 'Add your birth details to see your Kundli.',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 210, child: ZodiacWheel()),
            const SizedBox(height: 28),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontSize: 19, height: 1.35),
            ),
            const SizedBox(height: 8),
            Text(
              'Date, time and place of birth are all we need.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.muted),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => context.push(Routes.newProfile),
              icon: const Icon(Icons.auto_awesome),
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
  const ComingSoonCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return CelestialCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.gold.withValues(alpha: 0.12),
              border: Border.all(color: c.gold.withValues(alpha: 0.5)),
            ),
            child: Icon(icon, color: c.gold, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.text,
                    fontWeight: FontWeight.w600,
                    fontSize: 15.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: c.muted, fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.gold.withValues(alpha: 0.6)),
            ),
            child: Text(
              'Soon',
              style: TextStyle(
                color: c.gold,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
