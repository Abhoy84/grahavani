import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/auth_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/cosmic/cosmic.dart';

/// A small dismissible card on Home inviting guests to create an account.
/// Hidden when sign-in is unavailable, when signed in, or once dismissed.
class SignInPromptCard extends ConsumerWidget {
  const SignInPromptCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authServiceProvider);
    final user = ref.watch(authUserProvider).value ?? auth.currentUser;
    final dismissed = ref.watch(signInPromptDismissedProvider);
    if (!auth.isAvailable || user != null || dismissed) return const SizedBox.shrink();

    final c = Celestial.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: CelestialCard(
        onTap: () => context.push(Routes.signIn),
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(
          children: [
            Icon(Icons.account_circle_outlined, color: c.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Create your account',
                      style: TextStyle(color: c.text, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text('Cloud backup is coming soon.',
                      style: TextStyle(color: c.muted, fontSize: 13)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Not now',
              icon: Icon(Icons.close, size: 20, color: c.muted),
              onPressed: () => ref.read(signInPromptDismissedProvider.notifier).dismiss(),
            ),
          ],
        ),
      ),
    );
  }
}
