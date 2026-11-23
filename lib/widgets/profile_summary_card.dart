import 'package:flutter/material.dart';

import '../core/utils/formatters.dart';
import '../data/geo/timezone_service.dart';
import '../data/models/birth_profile.dart';

/// Shows a profile's birth details including the resolved UTC offset.
class ProfileSummaryCard extends StatelessWidget {
  const ProfileSummaryCard({super.key, required this.profile, this.onEdit});

  final BirthProfile profile;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolved = TimezoneService.resolveProfile(profile);
    final offset = TimezoneService.formatOffset(resolved.offset);
    final zone = resolved.isOverride
        ? 'Manual offset UTC$offset'
        : '${profile.place.timezoneId} (UTC$offset'
            '${resolved.abbreviation.isNotEmpty && !resolved.abbreviation.startsWith(RegExp('[+-]')) ? ', ${resolved.abbreviation}' : ''})';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    profile.name.isEmpty ? '?' : profile.name.characters.first.toUpperCase(),
                    style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(profile.name,
                      style: theme.textTheme.titleLarge, overflow: TextOverflow.ellipsis),
                ),
                if (onEdit != null)
                  IconButton(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit birth details',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _row(context, Icons.cake_outlined, Fmt.birthLine(profile)),
            _row(context, Icons.place_outlined, profile.place.name),
            _row(context, Icons.explore_outlined,
                '${Fmt.latitude(profile.place.latitude)}, ${Fmt.longitude(profile.place.longitude)}'),
            _row(context, Icons.schedule_outlined, zone),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.secondary),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      );
}
