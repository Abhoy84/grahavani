import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_info.dart';
import '../../data/providers.dart';
import '../../widgets/empty_profile_prompt.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final titleStyle = Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600);

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(children: const [
              ComingSoonCard(
                  icon: Icons.calendar_month_outlined,
                  title: "Today's Panchang",
                  subtitle: 'Tithi, nakshatra, Rahu Kaal, Choghadiya'),
              SizedBox(height: 8),
              ComingSoonCard(
                  icon: Icons.favorite_border,
                  title: 'Kundli Milan',
                  subtitle: 'Marriage matching - 36 Guna'),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Settings', style: titleStyle),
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
              onChanged: (m) => m == null ? null : notifier.setThemeMode(m),
              items: const [
                DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
                DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('About', style: titleStyle),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About ${AppInfo.name}'),
            subtitle: const Text('Version ${AppInfo.version}'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: AppInfo.name,
              applicationVersion: AppInfo.version,
              applicationLegalese: '${AppInfo.disclaimer}\n\n${AppInfo.geonamesCredit}',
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
