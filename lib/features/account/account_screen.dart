import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/auth_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/cosmic/cosmic.dart';
import '../../widgets/profile_summary_card.dart';
import 'sign_in_screen.dart';

/// The signed-in person's account: details, sign out, delete account.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authServiceProvider);
    final user = ref.watch(authUserProvider).value ?? auth.currentUser;
    final ui = ref.watch(authControllerProvider);
    final c = Celestial.of(context);
    final scheme = Theme.of(context).colorScheme;

    Future<void> signOut() async {
      final ok = await ref.read(authControllerProvider.notifier).signOut();
      if (ok && context.mounted) leaveAccountScreen(context);
    }

    Future<void> delete() async {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete your account?'),
          content: const Text(
            'Your Grahavani account will be deleted for good. Kundlis and chats '
            'saved on this phone stay here. You can still use the app as a guest.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete account'),
            ),
          ],
        ),
      );
      if (sure != true) return;
      final ok = await ref.read(authControllerProvider.notifier).deleteAccount();
      if (ok && context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Your account was deleted.')));
        leaveAccountScreen(context);
      }
    }

    return CosmicScaffold(
      appBar: AppBar(title: const Text('Account')),
      body: user == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('You are using Grahavani as a guest.',
                        textAlign: TextAlign.center, style: TextStyle(color: c.text)),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.pushReplacement(Routes.signIn),
                      child: const Text('Sign in'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Center(child: ProfileAvatar(name: user.displayName, size: 84, active: true)),
                const SizedBox(height: 14),
                Text(user.displayName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall),
                if (user.email != null) ...[
                  const SizedBox(height: 4),
                  Text(user.email!, textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
                ],
                const SizedBox(height: 4),
                Text('Signed in with Google',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted, fontSize: 12.5)),
                const SizedBox(height: 22),
                CelestialCard(
                  child: Text(
                    'Your Kundlis and chats are stored on this phone. Optional cloud '
                    'backup is coming soon.',
                    style: TextStyle(color: c.text, height: 1.45),
                  ),
                ),
                const SizedBox(height: 22),
                if (ui.error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(ui.error!, style: TextStyle(color: scheme.onErrorContainer)),
                  ),
                  const SizedBox(height: 14),
                ],
                OutlinedButton.icon(
                  onPressed: ui.busy ? null : signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    foregroundColor: c.gold,
                    side: BorderSide(color: c.gold.withValues(alpha: 0.6)),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: ui.busy ? null : delete,
                  icon: Icon(Icons.delete_outline, color: scheme.error),
                  label: Text('Delete account', style: TextStyle(color: scheme.error)),
                ),
                if (ui.busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
    );
  }
}
