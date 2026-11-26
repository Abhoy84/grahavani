import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_info.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/chat_providers.dart';
import '../../data/providers.dart';
import '../chat/chat_screen.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/empty_profile_prompt.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final c = Celestial.of(context);

    return CosmicScaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                const GoldCaption('Jyotish tools'),
                _FeatureCard(
                  glyph: '☾',
                  title: 'Panchang',
                  subtitle:
                      'Tithi, nakshatra, Rahu Kaal, Choghadiya for any day',
                  onTap: () => context.push(Routes.panchang),
                ),
                const SizedBox(height: 10),
                _FeatureCard(
                  glyph: '♥',
                  title: 'Kundli Milan',
                  subtitle: 'Marriage matching: 36 gunas and Manglik check',
                  onTap: () => context.push(Routes.milan),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: GoldCaption('Settings'),
          ),
          ListTile(
            leading: const Icon(Icons.grid_view_outlined),
            title: const Text('Chart style'),
            trailing: SegmentedButton<ChartStyle>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ChartStyle.north, label: Text('North')),
                ButtonSegment(value: ChartStyle.south, label: Text('South')),
              ],
              selected: {settings.chartStyle},
              onSelectionChanged: (s) => notifier.setChartStyle(s.first),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Theme'),
            trailing: DropdownButton<ThemeMode>(
              value: settings.themeMode,
              underline: const SizedBox.shrink(),
              dropdownColor: c.isDark
                  ? const Color(0xFF1C1842)
                  : AppColors.parchment,
              onChanged: (m) => m == null ? null : notifier.setThemeMode(m),
              items: const [
                DropdownMenuItem(
                  value: ThemeMode.dark,
                  child: Text('Cosmic night'),
                ),
                DropdownMenuItem(
                  value: ThemeMode.light,
                  child: Text('Parchment'),
                ),
                DropdownMenuItem(
                  value: ThemeMode.system,
                  child: Text('System'),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.key_outlined),
            title: const Text('AI Astrologer key'),
            subtitle: Text(() {
              ref.watch(apiKeyProvider);
              return switch (ref.read(apiKeyProvider.notifier).source) {
                ApiKeySource.custom => 'Using your own Gemini key',
                ApiKeySource.build => 'Using the build-time Gemini key',
                ApiKeySource.builtIn => 'Using the default Gemini key',
                null => 'Not set',
              };
            }()),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showApiKeyDialog(context, ref),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: GoldCaption('About'),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About ${AppInfo.name}'),
            subtitle: const Text('Version ${AppInfo.version}'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: AppInfo.name,
              applicationVersion: AppInfo.version,
              applicationLegalese:
                  '${AppInfo.disclaimer}\n\n${AppInfo.geonamesCredit}',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Privacy'),
            subtitle: Text('Your birth details are stored only on this phone.'),
          ),
          const ListTile(
            leading: Icon(Icons.gavel_outlined),
            title: Text('Disclaimer'),
            subtitle: Text(AppInfo.disclaimer),
          ),
          const ListTile(
            leading: Icon(Icons.public),
            title: Text('Data credits'),
            subtitle: Text(AppInfo.geonamesCredit),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.glyph,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String glyph;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return CelestialCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.gold.withValues(alpha: 0.12),
              border: Border.all(color: c.gold.withValues(alpha: 0.6)),
            ),
            child: Text(
              glyph,
              style: TextStyle(color: c.gold, fontSize: 20, height: 1),
            ),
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
                    fontFamily: AppTheme.serif,
                    fontWeight: FontWeight.w600,
                    fontSize: 16.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: c.gold),
        ],
      ),
    );
  }
}
