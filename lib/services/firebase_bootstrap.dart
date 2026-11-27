import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Starts Firebase once, for everything that needs it (sign-in now; backup and
/// the AI later). Never throws: if the app has no Firebase configuration
/// (no google-services.json), [ensureInitialized] returns the reason and the
/// app keeps working in guest mode.
abstract final class FirebaseBootstrap {
  static Future<String?>? _started;

  /// Null when Firebase is ready, otherwise why it is not.
  static Future<String?> ensureInitialized() => _started ??= _start();

  static Future<String?> _start() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      return null;
    } catch (e) {
      debugPrint('Firebase not configured: $e');
      return 'Firebase is not configured: $e';
    }
  }

  /// For tests.
  @visibleForTesting
  static void reset() => _started = null;
}
