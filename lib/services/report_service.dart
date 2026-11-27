import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_info.dart';
import 'firebase_bootstrap.dart';

/// The reasons offered when reporting an AI answer.
abstract final class AiReportReasons {
  static const all = [
    'Offensive or harmful',
    'Frightening or fear-mongering',
    'Medical, legal or financial advice',
    'Inaccurate or made up',
    'Something else',
  ];
}

/// Sends a person's report about an AI answer to the developer (Google Play
/// requires apps with AI-generated content to offer this).
///
/// PRIVACY: only the answer text and the chosen reason are sent. Never the
/// question, the chart, the profile or who reported it.
abstract class AiReportService {
  Future<void> sendReport({required String reply, required String reason});
}

/// Used when Firebase is not configured: reporting then fails (the answer is
/// still hidden on the phone).
class UnavailableAiReportService implements AiReportService {
  const UnavailableAiReportService([this.reason]);

  final String? reason;

  @override
  Future<void> sendReport({required String reply, required String reason}) =>
      Future.error(StateError(this.reason ?? 'Reporting is not available'));
}

/// Writes reports to the Firestore collection `ai_reports`. The rules in
/// firebase/firestore.rules allow create-only writes with exactly these fields.
class FirestoreAiReportService implements AiReportService {
  const FirestoreAiReportService._();

  static Future<AiReportService> initialize() async {
    final problem = await FirebaseBootstrap.ensureInitialized();
    return problem == null ? const FirestoreAiReportService._() : UnavailableAiReportService(problem);
  }

  /// Longest reply stored; longer ones are cut (the rules enforce the same).
  static const maxReplyLength = 4000;

  @override
  Future<void> sendReport({required String reply, required String reason}) {
    final text = reply.length > maxReplyLength ? reply.substring(0, maxReplyLength) : reply;
    return FirebaseFirestore.instance.collection('ai_reports').add({
      'reply': text,
      'reason': reason,
      'appVersion': AppInfo.version,
      'createdAt': FieldValue.serverTimestamp(),
    }).timeout(const Duration(seconds: 15));
  }
}
