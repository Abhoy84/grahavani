import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/secrets.dart';
import '../services/ai_service.dart';
import '../services/astro_context.dart';
import '../services/report_service.dart';
import 'db/local_store.dart';
import 'kundli_providers.dart';
import 'providers.dart';

/// Where the active Gemini key comes from.
enum ApiKeySource { custom, build, builtIn }

/// Gemini API key, in order of preference: the one the user saved in
/// settings, one passed at build time with `--dart-define=GEMINI_API_KEY=...`,
/// then the app's built-in default ([Secrets.geminiApiKey]).
class ApiKeyNotifier extends Notifier<String?> {
  static const _buildKey = String.fromEnvironment('GEMINI_API_KEY');

  @override
  String? build() {
    final saved = customKey;
    if (saved != null) return saved;
    if (_buildKey.isNotEmpty) return _buildKey;
    return Secrets.geminiApiKey.isEmpty ? null : Secrets.geminiApiKey;
  }

  /// The key the user saved on this phone, if any.
  String? get customKey {
    final saved = ref
        .read(localStoreProvider)
        .getSetting<String>(SettingKeys.geminiApiKey);
    return saved == null || saved.trim().isEmpty ? null : saved.trim();
  }

  ApiKeySource? get source => customKey != null
      ? ApiKeySource.custom
      : _buildKey.isNotEmpty
      ? ApiKeySource.build
      : Secrets.geminiApiKey.isNotEmpty
      ? ApiKeySource.builtIn
      : null;

  /// Saves [key] on this phone; null or blank goes back to the default key.
  Future<void> set(String? key) async {
    final k = key?.trim();
    await ref
        .read(localStoreProvider)
        .setSetting(
          SettingKeys.geminiApiKey,
          k == null || k.isEmpty ? null : k,
        );
    ref.invalidateSelf();
  }
}

final apiKeyProvider = NotifierProvider<ApiKeyNotifier, String?>(
  ApiKeyNotifier.new,
);

/// A question another screen wants to put in the chat box (for example
/// "Ask Vaani about this week"). The chat takes it and clears it; the
/// person still presses Send, so no free question is used by surprise.
class ChatDraft extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? text) => state = text;
}

final chatDraftProvider = NotifierProvider<ChatDraft, String?>(ChatDraft.new);

/// Sends reports about AI answers. Overridden in main() with the Firestore
/// service, or the unavailable one when Firebase is not configured.
final aiReportServiceProvider = Provider<AiReportService>(
  (ref) => const UnavailableAiReportService(),
);

/// The AI backend, or null until an API key is set. Overridden in tests.
final astrologerBackendProvider = Provider<AstrologerBackend?>((ref) {
  final key = ref.watch(apiKeyProvider);
  return key == null ? null : GeminiAstrologer(key);
});

class ChatState {
  const ChatState({this.messages = const [], this.pending, this.error});

  final List<ChatTurn> messages;

  /// The answer being written right now ('' before the first words arrive),
  /// or null when idle.
  final String? pending;
  final AstrologerException? error;

  bool get busy => pending != null;

  ChatState copyWith({
    List<ChatTurn>? messages,
    String? Function()? pending,
    AstrologerException? Function()? error,
  }) => ChatState(
    messages: messages ?? this.messages,
    pending: pending == null ? this.pending : pending(),
    error: error == null ? this.error : error(),
  );
}

/// Conversation with the AI Astrologer about the active profile's chart.
class ChatNotifier extends Notifier<ChatState> {
  String? _profileId;

  @override
  ChatState build() {
    final profile = ref.watch(activeProfileProvider);
    _profileId = profile?.id;
    if (profile == null) return const ChatState();
    final saved = ref.read(localStoreProvider).loadChat(profile.id);
    return ChatState(messages: [for (final m in saved) ?_tryParse(m)]);
  }

  static ChatTurn? _tryParse(Map<String, dynamic> m) {
    try {
      return ChatTurn.fromJson(m);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    final id = _profileId;
    if (id == null) return;
    await ref.read(localStoreProvider).saveChat(id, [
      for (final m in state.messages) m.toJson(),
    ]);
  }

  /// Asks [question]. The answer streams into [ChatState.pending].
  ///
  /// [spoken] asks for a short answer meant to be read aloud (voice call).
  Future<void> send(String question, {bool spoken = false}) async {
    final q = question.trim();
    if (q.isEmpty || state.busy) return;
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatTurn(fromUser: true, text: q, at: DateTime.now()),
      ],
      error: () => null,
    );
    await _save();
    await _answer(spoken: spoken);
  }

  /// Asks the last unanswered question again after an error.
  Future<void> retry() async {
    if (state.busy || state.messages.isEmpty || !state.messages.last.fromUser)
      return;
    state = state.copyWith(error: () => null);
    await _answer();
  }

  /// Hides the AI answer at [index] and reports it to the developer. The
  /// answer stays hidden even when the report could not be sent; returns
  /// whether it was sent.
  Future<bool> report(int index, String reason) async {
    if (index < 0 || index >= state.messages.length) return false;
    final target = state.messages[index];
    if (target.fromUser || target.reported) return false;
    state = state.copyWith(
      messages: [...state.messages]..[index] = target.copyWith(reported: true),
    );
    await _save();
    try {
      await ref.read(aiReportServiceProvider).sendReport(reply: target.text, reason: reason);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The chart summary the AI receives: planets, houses, dashas and today's
  /// transits, never the name or birth details. Also used by the voice call.
  Future<String> chartContext() async {
    final profile = ref.read(activeProfileProvider);
    if (profile == null) {
      throw const AstrologerException('Add your birth details to consult Vaani.');
    }
    final bundle = await ref.read(kundliProvider.future);
    if (bundle == null) {
      throw const AstrologerException(
        'Your Kundli is still being prepared. Please try again in a moment.',
      );
    }
    TodaySky? today;
    try {
      today = await ref.read(todaySkyProvider.future);
    } catch (_) {
      today = null; // Transits are a bonus; answer from the birth chart alone.
    }
    return AstroContext.build(profile: profile, bundle: bundle, today: today);
  }

  /// Saves a question and answer from the natural-voice call, so the chat
  /// shows them and later answers remember them.
  Future<void> addVoiceTurn(String question, String answer) async {
    final q = question.trim();
    final a = answer.trim();
    if (q.isEmpty || a.isEmpty || _profileId == null) return;
    final now = DateTime.now();
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatTurn(fromUser: true, text: q, at: now),
        ChatTurn(fromUser: false, text: a, at: now),
      ],
    );
    await _save();
  }

  Future<void> clear() async {
    if (state.busy) return;
    state = const ChatState();
    await _save();
  }

  Future<void> _answer({bool spoken = false}) async {
    final backend = ref.read(astrologerBackendProvider);
    final profile = ref.read(activeProfileProvider);
    if (backend == null || profile == null) {
      state = state.copyWith(
        error: () => const AstrologerException(
          'Add your Divya Kunji to consult Vaani.',
          badKey: true,
        ),
      );
      return;
    }
    final profileId = profile.id;
    state = state.copyWith(pending: () => '');

    var answer = '';
    try {
      final context = await chartContext();
      // Answers the person reported are not sent back to the AI.
      final history = [
        for (final m in state.messages.sublist(0, state.messages.length - 1))
          if (!m.reported) m,
      ];
      final question = state.messages.last.text;

      await for (final piece in backend.reply(
        chartContext: context,
        history: history,
        question: question,
        spoken: spoken,
      )) {
        if (!ref.mounted || _profileId != profileId) return;
        answer = piece; // The whole answer so far.
        state = state.copyWith(pending: () => answer);
      }
      if (!ref.mounted || _profileId != profileId) return;
      final text = answer.trim();
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatTurn(
            fromUser: false,
            text: text.isEmpty
                ? 'I could not find an answer to that. Please ask again.'
                : text,
            at: DateTime.now(),
          ),
        ],
        pending: () => null,
      );
      await _save();
    } on AstrologerException catch (e) {
      if (!ref.mounted || _profileId != profileId) return;
      state = state.copyWith(pending: () => null, error: () => e);
    } catch (_) {
      if (!ref.mounted || _profileId != profileId) return;
      state = state.copyWith(
        pending: () => null,
        error: () => const AstrologerException(AstrologerMessages.general),
      );
    }
  }
}

final chatProvider = NotifierProvider<ChatNotifier, ChatState>(
  ChatNotifier.new,
);
