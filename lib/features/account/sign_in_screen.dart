import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/auth_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/cosmic/cosmic.dart';

/// Leaves a sign-in or account screen: back if possible, otherwise Home.
void leaveAccountScreen(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(Routes.home);
  }
}

/// Optional sign-in. Guests lose nothing: every feature works without an
/// account, which the screen says plainly.
class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = ref.watch(authServiceProvider).isAvailable;
    final ui = ref.watch(authControllerProvider);
    final c = Celestial.of(context);
    final theme = Theme.of(context);

    Future<void> google() async {
      final ok = await ref.read(authControllerProvider.notifier).signInWithGoogle();
      if (ok && context.mounted) leaveAccountScreen(context);
    }

    return CosmicScaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => leaveAccountScreen(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Center(
            child: SizedBox(
              width: 150,
              child: ZodiacWheel(
                centre: Text('✧', style: TextStyle(color: c.gold, fontSize: 34, height: 1)),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Create your Grahavani account',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'An account lets Grahavani recognise you on any phone. Cloud backup of '
            'your Kundlis is coming soon and will be optional.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          CelestialCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _point(c, 'No account is needed for your Kundli, charts, Panchang or Milan.'),
                _point(c, 'Signing in does not upload your Kundlis; they stay on this phone.'),
                _point(c, 'You can sign out or delete your account at any time.'),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (ui.error != null) ...[
            _Notice(ui.error!),
            const SizedBox(height: 14),
          ],
          if (!available) ...[
            const _Notice(
              'Sign-in is not available in this version of the app yet. '
              'You can keep using Grahavani as a guest.',
            ),
            const SizedBox(height: 14),
          ],
          FilledButton.icon(
            onPressed: available && !ui.busy ? google : null,
            icon: ui.busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.account_circle_outlined),
            label: const Text('Continue with Google'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: ui.busy ? null : () => leaveAccountScreen(context),
            child: Text('Continue as guest', style: TextStyle(color: c.gold)),
          ),
        ],
      ),
    );
  }

  static Widget _point(Celestial c, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('✦', style: TextStyle(color: c.gold, fontSize: 12)),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: TextStyle(color: c.text, height: 1.4))),
          ],
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: scheme.onTertiaryContainer),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: scheme.onTertiaryContainer))),
        ],
      ),
    );
  }
}
