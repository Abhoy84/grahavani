import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/auth_providers.dart';
import 'data/db/local_store.dart';
import 'data/geo/timezone_service.dart';
import 'data/providers.dart';
import 'data/chat_providers.dart';
import 'services/auth/firebase_auth_service.dart';
import 'services/report_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  TimezoneService.ensureInitialized();
  final store = await LocalStore.open();
  // Falls back to guest-only mode if Firebase is not configured, so the
  // offline features always work.
  final auth = await FirebaseAuthService.initialize();
  final reports = await FirestoreAiReportService.initialize();

  runApp(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        authServiceProvider.overrideWithValue(auth),
        aiReportServiceProvider.overrideWithValue(reports),
      ],
      child: const GrahavaniApp(),
    ),
  );
}
