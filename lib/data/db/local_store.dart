import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart' show Uint8List;
import 'package:hive_ce/hive_ce.dart';
import 'package:path_provider/path_provider.dart';

import '../models/birth_profile.dart';

/// On-device storage. Birth details are kept only here; the AI chat receives
/// just the calculated chart (see AstroContext).
///
/// Boxes:
/// * `profiles` - profile id -> JSON string
/// * `settings` - simple key/value app settings
/// * `chats` - profile id -> JSON list of AI Astrologer messages
class LocalStore {
  LocalStore._(this._profiles, this._settings, this._chats);

  final Box<String> _profiles;
  final Box<dynamic> _settings;
  final Box<String> _chats;

  /// Opens the app's boxes in the private app-support directory
  /// (IndexedDB on web).
  static Future<LocalStore> open() async {
    final path = kIsWeb ? null : '${(await getApplicationSupportDirectory()).path}/grahavani';
    return openAt(path);
  }

  /// Opens the boxes at [path]. Also used by tests with a temp directory.
  static Future<LocalStore> openAt(String? path) async {
    Hive.init(path);
    return LocalStore._(
      await Hive.openBox<String>('profiles'),
      await Hive.openBox<dynamic>('settings'),
      await Hive.openBox<String>('chats'),
    );
  }

  /// In-memory boxes for widget tests: no disk I/O, so writes complete under
  /// the fake test clock (real file writes never finish there).
  @visibleForTesting
  static Future<LocalStore> inMemory() async => LocalStore._(
        await Hive.openBox<String>('profiles', bytes: Uint8List(0)),
        await Hive.openBox<dynamic>('settings', bytes: Uint8List(0)),
        await Hive.openBox<String>('chats', bytes: Uint8List(0)),
      );

  // ---- profiles ----
  List<BirthProfile> loadProfiles() {
    final list = <BirthProfile>[];
    for (final raw in _profiles.values) {
      try {
        list.add(BirthProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Skip corrupted entries instead of crashing the app.
      }
    }
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  Future<void> saveProfile(BirthProfile p) =>
      _profiles.put(p.id, jsonEncode(p.toJson()));

  Future<void> deleteProfile(String id) => _profiles.delete(id);

  // ---- AI chat history ----
  List<Map<String, dynamic>> loadChat(String profileId) {
    final raw = _chats.get(profileId);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveChat(String profileId, List<Map<String, dynamic>> messages) =>
      messages.isEmpty ? _chats.delete(profileId) : _chats.put(profileId, jsonEncode(messages));

  Future<void> deleteChat(String profileId) => _chats.delete(profileId);

  // ---- settings ----
  T? getSetting<T>(String key) => _settings.get(key) as T?;

  Future<void> setSetting(String key, Object? value) =>
      value == null ? _settings.delete(key) : _settings.put(key, value);
}

abstract final class SettingKeys {
  static const onboardingDone = 'onboardingDone';
  static const activeProfileId = 'activeProfileId';
  static const themeMode = 'themeMode'; // system | light | dark
  static const chartStyle = 'chartStyle'; // north | south
  static const geminiApiKey = 'geminiApiKey';
  static const signInPromptDismissed = 'signInPromptDismissed';
  static const callLanguage = 'callLanguage'; // en_IN | hi_IN | bn_IN
  static const callVoiceMode = 'callVoiceMode'; // natural | basic
  static const callVoiceName = 'callVoiceName'; // a Gemini voice, see VaaniVoice
  static const vaaniLook = 'vaaniLook'; // realistic | illustrated
}
