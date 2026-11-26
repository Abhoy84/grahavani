/// Built-in credentials.
///
/// WARNING: anything here ships inside the app and can be extracted from it.
/// Do not commit this file to a public repository. For a public release,
/// move AI calls behind Firebase AI Logic (with App Check) or your own server.
abstract final class Secrets {
  /// Default Gemini API key, used until the user saves their own in
  /// More > Settings > AI Astrologer key.
  static const geminiApiKey =
      'AQ.Ab8RN6K8j_rvhq0qDY_ektU4LplPIh8e51NYhBQu2j5ndyMXMQ';
}
