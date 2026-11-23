import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../widgets/empty_profile_prompt.dart';

/// AI Astrologer tab. Built in Phase 4.
class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(activeProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('AI Astrologer')),
      body: profile == null
          ? const EmptyProfilePrompt(message: 'Add your birth details to chat with the AI Astrologer.')
          : const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: ComingSoonCard(
                  icon: Icons.auto_awesome,
                  title: 'AI Astrologer is coming soon',
                  subtitle: 'Ask about career, marriage, health and more - answered from your own chart.',
                ),
              ),
            ),
    );
  }
}
