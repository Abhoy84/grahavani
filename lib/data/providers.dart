import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db/local_store.dart';
import 'geo/city_repository.dart';
import 'geo/current_location.dart';
import 'geo/online_place_search.dart';
import 'models/birth_profile.dart';

/// Overridden in main() with the opened store.
final localStoreProvider = Provider<LocalStore>(
  (ref) => throw UnimplementedError('localStoreProvider must be overridden'),
);

/// Loads the offline city list once, in the background.
final cityRepositoryProvider =
    FutureProvider<CityRepository>((ref) => CityRepository.load());

/// OpenStreetMap search for places missing from the offline list.
final onlinePlaceSearchProvider = Provider<OnlinePlaceSearch>((ref) => PhotonPlaceSearch());

/// The phone's location, asked for only when the person taps it.
final currentLocationProvider =
    Provider<CurrentLocationService>((ref) => const DeviceLocationService());

// ---------------------------------------------------------------- profiles

class ProfilesNotifier extends Notifier<List<BirthProfile>> {
  LocalStore get _store => ref.read(localStoreProvider);

  @override
  List<BirthProfile> build() => ref.watch(localStoreProvider).loadProfiles();

  BirthProfile? byId(String id) {
    for (final p in state) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> upsert(BirthProfile p) async {
    await _store.saveProfile(p);
    final i = state.indexWhere((e) => e.id == p.id);
    state = i < 0 ? [...state, p] : ([...state]..[i] = p);
    // The first profile becomes the active one automatically.
    if (ref.read(activeProfileIdProvider) == null) {
      await ref.read(activeProfileIdProvider.notifier).select(p.id);
    }
  }

  Future<void> delete(String id) async {
    await _store.deleteProfile(id);
    await _store.deleteChat(id);
    state = state.where((p) => p.id != id).toList();
    if (ref.read(activeProfileIdProvider) == id) {
      await ref
          .read(activeProfileIdProvider.notifier)
          .select(state.isEmpty ? null : state.first.id);
    }
  }
}

final profilesProvider =
    NotifierProvider<ProfilesNotifier, List<BirthProfile>>(ProfilesNotifier.new);

class ActiveProfileIdNotifier extends Notifier<String?> {
  @override
  String? build() =>
      ref.watch(localStoreProvider).getSetting<String>(SettingKeys.activeProfileId);

  Future<void> select(String? id) async {
    await ref.read(localStoreProvider).setSetting(SettingKeys.activeProfileId, id);
    state = id;
  }
}

final activeProfileIdProvider =
    NotifierProvider<ActiveProfileIdNotifier, String?>(ActiveProfileIdNotifier.new);

/// The profile currently shown on Home / Kundli / Chat.
final activeProfileProvider = Provider<BirthProfile?>((ref) {
  final profiles = ref.watch(profilesProvider);
  final id = ref.watch(activeProfileIdProvider);
  if (profiles.isEmpty) return null;
  return profiles.firstWhere((p) => p.id == id, orElse: () => profiles.first);
});

// ---------------------------------------------------------------- settings

enum ChartStyle {
  north('North Indian'),
  south('South Indian');

  const ChartStyle(this.label);
  final String label;
}

class AppSettings {
  const AppSettings({
    required this.onboardingDone,
    required this.themeMode,
    required this.chartStyle,
  });

  final bool onboardingDone;
  final ThemeMode themeMode;
  final ChartStyle chartStyle;

  AppSettings copyWith({bool? onboardingDone, ThemeMode? themeMode, ChartStyle? chartStyle}) =>
      AppSettings(
        onboardingDone: onboardingDone ?? this.onboardingDone,
        themeMode: themeMode ?? this.themeMode,
        chartStyle: chartStyle ?? this.chartStyle,
      );
}

class SettingsNotifier extends Notifier<AppSettings> {
  LocalStore get _store => ref.read(localStoreProvider);

  @override
  AppSettings build() {
    final s = ref.watch(localStoreProvider);
    return AppSettings(
      onboardingDone: s.getSetting<bool>(SettingKeys.onboardingDone) ?? false,
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == s.getSetting<String>(SettingKeys.themeMode),
        orElse: () => ThemeMode.dark,
      ),
      chartStyle: ChartStyle.values.firstWhere(
        (c) => c.name == s.getSetting<String>(SettingKeys.chartStyle),
        orElse: () => ChartStyle.north,
      ),
    );
  }

  Future<void> completeOnboarding() async {
    await _store.setSetting(SettingKeys.onboardingDone, true);
    state = state.copyWith(onboardingDone: true);
  }

  Future<void> setThemeMode(ThemeMode m) async {
    await _store.setSetting(SettingKeys.themeMode, m.name);
    state = state.copyWith(themeMode: m);
  }

  Future<void> setChartStyle(ChartStyle c) async {
    await _store.setSetting(SettingKeys.chartStyle, c.name);
    state = state.copyWith(chartStyle: c);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
