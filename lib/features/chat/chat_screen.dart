import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/chat_providers.dart';
import '../../data/providers.dart';
import '../../services/ai_service.dart';
import '../../services/report_service.dart';
import '../../services/voice_service.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/empty_profile_prompt.dart';
import 'answer_text.dart';

/// Vaani: the AI Vedic astrologer, answering from the active profile's own chart.
class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    final hasKey = ref.watch(apiKeyProvider) != null;
    final chat = ref.watch(chatProvider);

    return CosmicScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Vaani'),
            Text(
              'AI Vedic astrologer',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.4,
                color: Celestial.of(context).muted,
              ),
            ),
          ],
        ),
        actions: [
          if (profile != null && hasKey)
            IconButton(
              tooltip: 'Call Vaani',
              icon: const Icon(Icons.videocam_rounded),
              onPressed: chat.busy ? null : () => context.push(Routes.call),
            ),
          if (profile != null && hasKey)
            PopupMenuButton<String>(
              tooltip: 'Chat options',
              onSelected: (v) async {
                if (v == 'clear') {
                  final ok = await _confirm(
                    context,
                    'Clear this conversation?',
                    'All messages with Vaani for ${profile.name} will be removed.',
                  );
                  if (ok) await ref.read(chatProvider.notifier).clear();
                } else if (v == 'key' && context.mounted) {
                  await showApiKeyDialog(context, ref);
                }
              },
              itemBuilder: (_) => [
                if (chat.messages.isNotEmpty && !chat.busy)
                  const PopupMenuItem(
                    value: 'clear',
                    child: Text('Clear chat'),
                  ),
                const PopupMenuItem(value: 'key', child: Text('Divya Kunji')),
              ],
            ),
        ],
      ),
      body: profile == null
          ? const EmptyProfilePrompt(
              message: 'Add your birth details to consult Vaani.',
            )
          : !hasKey
          ? const _KeySetup()
          : const _ChatBody(),
    );
  }
}

Future<bool> _confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    ) ??
    false;

/// Dialog to set your own Divya Kunji (access key) or go back to the default one.
Future<void> showApiKeyDialog(BuildContext context, WidgetRef ref) async {
  final notifier = ref.read(apiKeyProvider.notifier);
  // Only the user's own key is shown; the built-in default stays hidden.
  final custom = notifier.customKey;
  final controller = TextEditingController(text: custom ?? '');
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Divya Kunji'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            custom != null
                ? 'You are using your own Divya Kunji. It is stored only on this phone.'
                : "You are using the app's default Divya Kunji. Paste your own to use it instead.",
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Divya Kunji',
              hintText: 'Paste your Divya Kunji',
            ),
          ),
        ],
      ),
      actions: [
        if (custom != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Use default'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (result == null) return;
  // Saving an empty field changes nothing; "Use default" sends ''.
  if (result.trim().isEmpty && custom == null) return;
  await notifier.set(result);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.trim().isEmpty
                ? 'Switched back to the default Divya Kunji.'
                : 'Your Divya Kunji is saved.',
          ),
        ),
      );
  }
}

// ------------------------------------------------------------- key setup

class _KeySetup extends ConsumerStatefulWidget {
  const _KeySetup();

  @override
  ConsumerState<_KeySetup> createState() => _KeySetupState();
}

class _KeySetupState extends ConsumerState<_KeySetup> {
  final _key = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_key.text.trim().isEmpty) return;
    setState(() => _saving = true);
    await ref.read(apiKeyProvider.notifier).set(_key.text);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    Widget step(String n, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$n.  ',
            style: TextStyle(color: c.gold, fontWeight: FontWeight.w800),
          ),
          Expanded(
            child: Text(text, style: TextStyle(color: c.text, height: 1.4)),
          ),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        Center(
          child: SizedBox(
            width: 170,
            child: ZodiacWheel(
              centre: Text(
                '✧',
                style: TextStyle(color: c.gold, fontSize: 38, height: 1),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Connect Vaani',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Vaani answers from your own Kundli, dasha and today\'s transits. '
          'All you need is a free Divya Kunji from Google.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, height: 1.5),
        ),
        const SizedBox(height: 20),
        CelestialCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              step(
                '1',
                'Open aistudio.google.com/apikey and sign in with Google.',
              ),
              step(
                '2',
                'Tap "Create API key" on that page and copy the code. '
                'This is your Divya Kunji.',
              ),
              step('3', 'Paste it below.'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                      const ClipboardData(
                        text: 'https://aistudio.google.com/apikey',
                      ),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Link copied. Open it in your browser.',
                          ),
                        ),
                      );
                    }
                  },
                  icon: Icon(Icons.link, color: c.gold),
                  label: Text('Copy link', style: TextStyle(color: c.gold)),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _key,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                onSubmitted: (_) => _save(),
                decoration: const InputDecoration(
                  labelText: 'Divya Kunji',
                  hintText: 'AIza...',
                  prefixIcon: Icon(Icons.key_outlined),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Start chatting'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Your Divya Kunji is stored only on this phone. Your calculated chart, gender and questions are '
          'sent to Google to generate answers. Your name, birth date, time and place are '
          'not sent.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- chat body

class _ChatBody extends ConsumerStatefulWidget {
  const _ChatBody();

  @override
  ConsumerState<_ChatBody> createState() => _ChatBodyState();
}

class _ChatBodyState extends ConsumerState<_ChatBody> {
  final _input = TextEditingController();
  final _voice = VoiceService();
  bool _listening = false;

  static const suggestions = [
    'What does my chart say about my career?',
    'When is a good time for marriage?',
    'How is my current dasha for me?',
    'What are my strengths according to my Moon sign?',
    'How will this year go for my finances?',
    'Which remedies suit my chart?',
  ];

  @override
  void initState() {
    super.initState();
    // A question handed over from another screen before the chat existed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeDraft(ref.read(chatDraftProvider)));
  }

  void _takeDraft(String? draft) {
    if (!mounted || draft == null || draft.isEmpty) return;
    _input.value = TextEditingValue(
      text: draft,
      selection: TextSelection.collapsed(offset: draft.length),
    );
    ref.read(chatDraftProvider.notifier).set(null);
  }

  @override
  void dispose() {
    _input.dispose();
    if (_listening) _voice.cancelListening();
    super.dispose();
  }

  void _send([String? text]) {
    final q = (text ?? _input.text).trim();
    if (q.isEmpty) return;
    if (_listening) _toggleMic();
    _input.clear();
    FocusScope.of(context).unfocus();
    ref.read(chatProvider.notifier).send(q);
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _voice.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final ok = _voice.isAvailable || await _voice.init();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Voice input is not available. Please allow microphone access.',
          ),
        ),
      );
      return;
    }
    setState(() => _listening = true);
    await _voice.startListening((words, isFinal) {
      if (!mounted) return;
      _input.value = TextEditingValue(
        text: words,
        selection: TextSelection.collapsed(offset: words.length),
      );
      if (isFinal) setState(() => _listening = false);
    });
  }

  /// Asks why, hides the answer and sends the report.
  Future<void> _report(int index) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Report this answer'),
        children: [
          for (final r in AiReportReasons.all)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, r),
              child: Text(r),
            ),
        ],
      ),
    );
    if (reason == null) return;
    final sent = await ref.read(chatProvider.notifier).report(index, reason);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            sent
                ? 'Thank you. The answer is hidden and has been reported.'
                : 'The answer is hidden. The report could not be sent; '
                    'please check your internet connection.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider);
    final c = Celestial.of(context);
    final profile = ref.watch(activeProfileProvider)!;
    // A question handed over while the chat was already open in the background.
    ref.listen(chatDraftProvider, (_, draft) => _takeDraft(draft));

    // Newest at the bottom: the list is reversed so it stays scrolled down.
    final items = <Widget>[
      if (chat.error != null) _ErrorCard(error: chat.error!),
      if (chat.pending != null)
        _AnswerBubble(text: chat.pending!, writing: true),
      for (var i = chat.messages.length - 1; i >= 0; i--)
        if (chat.messages[i].fromUser)
          _UserBubble(chat.messages[i].text)
        else if (chat.messages[i].reported)
          const _ReportedNote()
        else
          _AnswerBubble(
            text: chat.messages[i].text,
            onReport: () => _report(i),
          ),
    ];

    return Column(
      children: [
        Expanded(
          child: chat.messages.isEmpty && !chat.busy
              ? _Welcome(
                  name: profile.name.split(' ').first,
                  suggestions: suggestions,
                  onAsk: _send,
                )
              : ListView(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  children: [
                    for (final w in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: w,
                      ),
                  ],
                ),
        ),
        _InputBar(
          controller: _input,
          busy: chat.busy,
          listening: _listening,
          onSend: _send,
          onMic: _toggleMic,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Text(
            'Astrology is guidance, not a substitute for professional advice.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 10.5),
          ),
        ),
      ],
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({
    required this.name,
    required this.suggestions,
    required this.onAsk,
  });

  final String name;
  final List<String> suggestions;
  final void Function(String) onAsk;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        Center(
          child: SizedBox(
            width: 150,
            child: ZodiacWheel(
              centre: Text(
                '✧',
                style: TextStyle(color: c.gold, fontSize: 34, height: 1),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Ask the stars, $name',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'I am Vaani, your AI Vedic astrologer. I read your own Kundli, running dasha and today\'s transits. Type or speak your question.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, height: 1.5),
        ),
        const SizedBox(height: 20),
        const GoldCaption('Try asking'),
        for (final q in suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CelestialCard(
              onTap: () => onAsk(q),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Text('✦', style: TextStyle(color: c.gold)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(q, style: TextStyle(color: c.text)),
                  ),
                  Icon(Icons.north_east, size: 16, color: c.muted),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                c.gold.withValues(alpha: 0.32),
                c.gold.withValues(alpha: 0.18),
              ],
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
            border: Border.all(color: c.gold.withValues(alpha: 0.6)),
          ),
          child: SelectableText(
            text,
            style: TextStyle(color: c.text, fontSize: 14.5, height: 1.4),
          ),
        ),
      ),
    );
  }
}

/// Shown where a reported AI answer was.
class _ReportedNote extends StatelessWidget {
  const _ReportedNote();

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 40),
      child: Text(
        'You reported this answer. It is hidden.',
        style: TextStyle(color: c.muted, fontStyle: FontStyle.italic, fontSize: 13),
      ),
    );
  }
}

class _AnswerBubble extends StatelessWidget {
  const _AnswerBubble({required this.text, this.writing = false, this.onReport});

  final String text;
  final bool writing;

  /// Shown as a "Report" action under finished answers.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.only(top: 2, right: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.gold.withValues(alpha: 0.14),
            border: Border.all(color: c.gold.withValues(alpha: 0.7)),
          ),
          child: Text(
            '✧',
            style: TextStyle(color: c.gold, fontSize: 15, height: 1),
          ),
        ),
        Expanded(
          child: CelestialCard(
            radius: 18,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: text.isEmpty
                ? Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.gold,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'Reading your chart...',
                          style: TextStyle(
                            color: c.muted,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectionArea(child: AnswerText(text)),
                      if (!writing && onReport != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              'AI-generated',
                              style: TextStyle(color: c.muted, fontSize: 11.5),
                            ),
                            const Spacer(),
                            TextButton.icon(
                              onPressed: onReport,
                              icon: Icon(Icons.flag_outlined, size: 16, color: c.muted),
                              label: Text(
                                'Report',
                                style: TextStyle(color: c.muted, fontSize: 12),
                              ),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 32),
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (writing) ...[
                        const SizedBox(height: 6),
                        Text(
                          '✦ ✦ ✦',
                          style: TextStyle(
                            color: c.gold.withValues(alpha: 0.7),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(width: 24),
      ],
    );
  }
}

class _ErrorCard extends ConsumerWidget {
  const _ErrorCard({required this.error});

  final AstrologerException error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Celestial.of(context);
    final offline = error.message == AstrologerMessages.offline;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: c.gold.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                offline ? Icons.wifi_off_rounded : Icons.nights_stay_outlined,
                color: c.gold,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  error.message,
                  style: TextStyle(color: c.text, height: 1.45),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (error.badKey)
                TextButton(
                  onPressed: () => showApiKeyDialog(context, ref),
                  child: Text('Change Kunji', style: TextStyle(color: c.gold)),
                ),
              TextButton.icon(
                onPressed: () => ref.read(chatProvider.notifier).retry(),
                icon: Icon(Icons.refresh, color: c.gold),
                label: Text('Try again', style: TextStyle(color: c.gold)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.busy,
    required this.listening,
    required this.onSend,
    required this.onMic,
  });

  final TextEditingController controller;
  final bool busy;
  final bool listening;
  final void Function([String?]) onSend;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.cardBorder)),
        color: c.isDark ? const Color(0xCC0A0820) : const Color(0xCCFFF8EA),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: busy ? null : (_) => onSend(),
              decoration: InputDecoration(
                hintText: listening
                    ? 'Listening...'
                    : 'Ask about your chart...',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: c.cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(
                    color: listening ? c.gold : c.cardBorder,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: c.gold, width: 1.4),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: listening ? 'Stop listening' : 'Speak',
            onPressed: busy ? null : onMic,
            icon: Icon(
              listening ? Icons.mic : Icons.mic_none,
              color: listening ? c.gold : c.muted,
            ),
          ),
          IconButton.filled(
            tooltip: 'Send',
            onPressed: busy ? null : () => onSend(),
            style: IconButton.styleFrom(
              backgroundColor: c.gold,
              foregroundColor: c.isDark ? AppColors.night : Colors.white,
              disabledBackgroundColor: c.gold.withValues(alpha: 0.3),
            ),
            icon: const Icon(Icons.arrow_upward),
          ),
        ],
      ),
    );
  }
}
