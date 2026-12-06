import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/cosmic/cosmic.dart';
import 'call_controller.dart';
import 'guru_avatar.dart';
import 'vaani_portrait.dart';

/// A voice call with Vaani that looks like a video call: the animated
/// Vaani fills the screen, listens, thinks and answers out loud.
class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({super.key, this.animate = true});

  /// False keeps the avatar still. It is also still when the phone asks
  /// for less motion (accessibility setting).
  final bool animate;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  final _started = DateTime.now();
  Timer? _clock;
  bool _captions = true;
  bool _portraitFailed = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(callProvider.notifier).start();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  String get _elapsed {
    final d = DateTime.now().difference(_started);
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _end() async {
    HapticFeedback.mediumImpact();
    await ref.read(callProvider.notifier).end();
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final call = ref.watch(callProvider);
    final c = Celestial.of(context);
    final notifier = ref.read(callProvider.notifier);
    final canSwitch = ref.watch(liveConnectorProvider) != null && call.mode != null;
    final assets = ref.watch(vaaniAssetsProvider).value;
    final look = ref.watch(vaaniLookProvider);
    final hasRealistic = assets != null && assets.any && !_portraitFailed;
    final animate = widget.animate && !MediaQuery.disableAnimationsOf(context);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) notifier.end();
      },
      child: CosmicBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: [
                _TopBar(
                  elapsed: _elapsed,
                  onClose: _end,
                  mode: canSwitch ? call.mode : null,
                  onSwitch: notifier.switchMode,
                  onVoice: () => _chooseVoice(context),
                ),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: _tapHint(call),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: call.problem != null ? null : notifier.interrupt,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: GuruAvatar(
                          phase: call.phase,
                          words: call.words,
                          level: call.level,
                          voiceLevel: call.mode == CallMode.natural ? call.voiceLevel : null,
                          animate: animate,
                          portrait: hasRealistic && look == VaaniLook.realistic
                              ? (pose) => VaaniPortrait(
                                  assets: assets,
                                  loudness: pose.phase == CallPhase.speaking ? (pose.voice ?? pose.mouth) : 0,
                                  animate: animate,
                                  onFailed: () => setState(() => _portraitFailed = true),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
                _Status(call: call),
                const SizedBox(height: 10),
                if (call.notice != null && !call.needsChoice) ...[
                  _Notice(text: call.notice!, onClose: notifier.dismissNotice),
                  const SizedBox(height: 8),
                ],
                if (call.needsChoice)
                  const _VoiceChoice()
                else if (call.problem != null)
                  _Problem(call: call)
                else if (_captions)
                  _Captions(call: call),
                const SizedBox(height: 14),
                if (!call.needsChoice)
                  _Controls(
                    call: call,
                    captions: _captions,
                    onCaptions: () => setState(() => _captions = !_captions),
                    onEnd: _end,
                  ),
                const SizedBox(height: 8),
                Text(
                  'AI guidance, not a real person. Astrology is not a substitute for professional advice.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _chooseVoice(BuildContext context) async {
    final current = ref.read(callProvider).voice;
    final picked = await showModalBottomSheet<VaaniVoice>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: RadioGroup<String>(
          groupValue: current.name,
          onChanged: (name) => Navigator.of(context).pop(VaaniVoice.byName(name)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Vaani's voice", style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              for (final v in VaaniVoice.all)
                RadioListTile<String>(value: v.name, title: Text(v.label), subtitle: Text(v.description)),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked != null) await ref.read(callProvider.notifier).setVoice(picked);
  }

  static String _tapHint(CallState s) => switch (s.phase) {
    CallPhase.speaking || CallPhase.thinking => 'Vaani. Tap to interrupt and speak',
    CallPhase.paused => 'Vaani. Tap to speak',
    _ => 'Vaani',
  };
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.elapsed,
    required this.onClose,
    this.mode,
    required this.onSwitch,
    required this.onVoice,
  });

  final String elapsed;
  final VoidCallback onClose;

  /// The voice in use; null hides the switch.
  final CallMode? mode;
  final VoidCallback onSwitch;
  final VoidCallback onVoice;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'End call',
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
            onPressed: onClose,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Vaani', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.gold),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'AI',
                        style: TextStyle(color: c.gold, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                Text(switch (mode) {
                  CallMode.natural => 'Voice call  ·  natural voice',
                  CallMode.basic => 'Voice call  ·  basic voice',
                  null => 'Voice call',
                }, style: TextStyle(color: c.muted, fontSize: 12)),
              ],
            ),
          ),
          Icon(Icons.circle, size: 8, color: Colors.redAccent.shade200),
          const SizedBox(width: 6),
          Text(
            elapsed,
            style: TextStyle(color: c.text, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          if (mode != null)
            PopupMenuButton<String>(
              tooltip: 'Call options',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) => v == 'voice' ? onVoice() : onSwitch(),
              itemBuilder: (_) => [
                if (mode == CallMode.natural) const PopupMenuItem(value: 'voice', child: Text("Vaani's voice")),
                PopupMenuItem(
                  value: 'switch',
                  child: Text(mode == CallMode.natural ? 'Switch to basic voice' : 'Switch to natural voice'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.call});

  final CallState call;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final natural = call.mode == CallMode.natural;
    final text = call.needsChoice
        ? 'Choose how Vaani talks'
        : switch (call.phase) {
            CallPhase.connecting => 'Connecting...',
            CallPhase.listening => natural ? 'Listening...  just speak' : 'Listening...',
            CallPhase.thinking => 'Reading your chart...',
            CallPhase.speaking => natural ? 'Speaking  ·  talk any time to interrupt' : 'Speaking  ·  tap to interrupt',
            CallPhase.paused =>
              call.muted ? 'Microphone off  ·  tap the mic to speak' : 'Tap Vaani or the mic to speak',
            CallPhase.ended => 'Call ended',
          };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: Text(
        text,
        key: ValueKey(text),
        style: TextStyle(color: c.gold, fontWeight: FontWeight.w600, letterSpacing: 0.3),
      ),
    );
  }
}

class _Captions extends StatelessWidget {
  const _Captions({required this.call});

  final CallState call;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    final showGuru = call.phase == CallPhase.speaking && call.saying.isNotEmpty;
    final showYou = !showGuru && call.heard.isNotEmpty;
    final text = showGuru ? call.saying : (showYou ? call.heard : '');
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: text.isEmpty ? 0 : 1,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        constraints: const BoxConstraints(minHeight: 64),
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              showGuru ? 'Vaani' : 'You',
              style: TextStyle(color: c.gold, fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              text,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.text, fontSize: 15, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: c.gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: c.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: c.text, fontSize: 13)),
          ),
          IconButton(
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close_rounded, size: 18, color: c.muted),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// First call: natural voice or basic voice.
class _VoiceChoice extends ConsumerWidget {
  const _VoiceChoice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Celestial.of(context);
    final n = ref.read(callProvider.notifier);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _ChoiceOption(
            title: 'Natural voice',
            badge: 'Recommended',
            points: const [
              'Hears your language by herself: Hindi, Bengali, English and more',
              'Talk over her any time and she stops to listen',
              "Your voice goes to Google's Gemini to be understood. On the free tier "
                  'Google may use it to improve its products.',
            ],
            onTap: () => n.choose(CallMode.natural),
          ),
          const SizedBox(height: 10),
          _ChoiceOption(
            title: 'Basic voice',
            points: const [
              "Uses your phone's own speech recognition and voice",
              'Only the words of your question go to Gemini',
              'Choose the language yourself; tap Vaani to interrupt',
            ],
            onTap: () => n.choose(CallMode.basic),
          ),
          const SizedBox(height: 8),
          Text(
            'You can switch any time from the call menu.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ChoiceOption extends StatelessWidget {
  const _ChoiceOption({required this.title, this.badge, required this.points, required this.onTap});

  final String title;
  final String? badge;
  final List<String> points;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Material(
      color: Colors.white.withValues(alpha: badge != null ? 0.10 : 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: badge != null ? c.gold : c.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: c.text)),
                        if (badge != null) ...[
                          Text(
                            badge!,
                            style: TextStyle(color: c.gold, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (final p in points)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('•  $p', style: TextStyle(color: c.muted, fontSize: 12, height: 1.3)),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.gold),
            ],
          ),
        ),
      ),
    );
  }
}

class _Problem extends ConsumerWidget {
  const _Problem({required this.call});

  final CallState call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Celestial.of(context);
    final n = ref.read(callProvider.notifier);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        children: [
          Text(
            call.problem!,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.text),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            alignment: WrapAlignment.center,
            children: [
              if (call.needsSettings) OutlinedButton(onPressed: n.openSettings, child: const Text('Open Settings')),
              FilledButton(onPressed: n.retry, child: const Text('Try again')),
            ],
          ),
        ],
      ),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls({required this.call, required this.captions, required this.onCaptions, required this.onEnd});

  final CallState call;
  final bool captions;
  final VoidCallback onCaptions;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(callProvider.notifier);
    final c = Celestial.of(context);
    final micOff = call.muted;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _RoundButton(
          tooltip: captions ? 'Hide captions' : 'Show captions',
          icon: captions ? Icons.closed_caption_rounded : Icons.closed_caption_off_rounded,
          onPressed: onCaptions,
        ),
        if (call.mode == CallMode.natural)
          Tooltip(
            message: 'Vaani hears your language by herself and answers in it',
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.translate_rounded, size: 20, color: c.text),
                  const SizedBox(width: 6),
                  Text('Auto', style: TextStyle(color: c.text)),
                ],
              ),
            ),
          )
        else
          PopupMenuButton<CallLanguage>(
            tooltip: 'Language you speak',
            initialValue: call.language,
            onSelected: n.setLanguage,
            itemBuilder: (_) => [for (final l in CallLanguage.all) PopupMenuItem(value: l, child: Text(l.label))],
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.translate_rounded, size: 20, color: c.text),
                  const SizedBox(width: 6),
                  Text(call.language.label, style: TextStyle(color: c.text)),
                ],
              ),
            ),
          ),
        _RoundButton(
          tooltip: micOff ? 'Turn microphone on' : 'Turn microphone off',
          icon: micOff ? Icons.mic_off_rounded : Icons.mic_rounded,
          highlighted: call.phase == CallPhase.listening,
          onPressed: n.toggleMute,
        ),
        _RoundButton(
          tooltip: 'End call',
          icon: Icons.call_end_rounded,
          color: const Color(0xFFD84A4A),
          onPressed: onEnd,
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color,
    this.highlighted = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = Celestial.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color ?? (highlighted ? c.gold.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.10)),
        shape: CircleBorder(side: highlighted ? BorderSide(color: c.gold) : BorderSide.none),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(width: 56, height: 56, child: Icon(icon, color: Colors.white)),
        ),
      ),
    );
  }
}
