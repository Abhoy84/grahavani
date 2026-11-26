import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../data/geo/timezone_service.dart';
import '../data/models/birth_profile.dart';
import 'cosmic/cosmic.dart';

/// Shows a profile's birth details including the resolved UTC offset.
class ProfileSummaryCard extends StatelessWidget {
  const ProfileSummaryCard({super.key, required this.profile, this.onEdit});

  final BirthProfile profile;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final resolved = TimezoneService.resolveProfile(profile);
    final offset = TimezoneService.formatOffset(resolved.offset);
    final zone = resolved.isOverride
        ? 'Manual offset UTC$offset'
        : '${profile.place.timezoneId} (UTC$offset'
              '${resolved.abbreviation.isNotEmpty && !resolved.abbreviation.startsWith(RegExp('[+-]')) ? ', ${resolved.abbreviation}' : ''})';

    return CelestialCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProfileAvatar(name: profile.name, size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  profile.name,
                  style: Theme.of(context).textTheme.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (onEdit != null)
                IconButton(
                  onPressed: onEdit,
                  color: c.gold,
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit birth details',
                ),
            ],
          ),
          const SizedBox(height: 12),
          const GoldRule(fade: true),
          const SizedBox(height: 6),
          _row(context, Icons.cake_outlined, Fmt.birthLine(profile)),
          _row(context, Icons.place_outlined, profile.place.name),
          _row(
            context,
            Icons.explore_outlined,
            '${Fmt.latitude(profile.place.latitude)}, ${Fmt.longitude(profile.place.longitude)}',
          ),
          _row(context, Icons.schedule_outlined, zone),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Celestial.of(context).gold),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: Celestial.of(context).text),
          ),
        ),
      ],
    ),
  );
}

/// Initial inside a gold ring.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    this.size = 44,
    this.active = false,
  });

  final String name;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: c.isDark
              ? const [Color(0xFF3B2A6B), Color(0xFF1A1440)]
              : const [Color(0xFFFFF1CF), Color(0xFFF1DDAF)],
        ),
        border: Border.all(color: c.gold, width: active ? 2 : 1.2),
        boxShadow: [if (active) BoxShadow(color: c.glow, blurRadius: 12)],
      ),
      child: Text(
        name.isEmpty ? '?' : name.characters.first.toUpperCase(),
        style: TextStyle(
          color: c.gold,
          fontFamily: AppTheme.serif,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}
