import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_info.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers.dart';
import '../../widgets/cosmic/cosmic.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _slides = [
    (
      icon: Icons.brightness_7_outlined,
      title: 'Your Vedic Kundli',
      text:
          'Accurate birth chart with Lagna, Navamsa, planets, nakshatras '
          'and houses - calculated right on your phone.',
    ),
    (
      icon: Icons.timeline_outlined,
      title: 'Dasha, Doshas & Panchang',
      text:
          'See your Vimshottari Dasha periods, Manglik and Sade Sati status, '
          'and your birth Panchang.',
    ),
    (
      icon: Icons.chat_bubble_outline,
      title: 'Ask Jyotish Guru',
      text:
          'Jyotish Guru, your AI Vedic astrologer, answers questions about '
          'career, love and more from your own chart. Type or speak.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(settingsProvider.notifier).completeOnboarding();
    if (!mounted) return;
    final hasProfiles = ref.read(profilesProvider).isNotEmpty;
    context.go(Routes.home);
    if (!hasProfiles) context.push('${Routes.newProfile}?first=1');
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _slides.length - 1;
    const c = Celestial.dark;
    return Theme(
      data: AppTheme.dark(),
      child: Scaffold(
        backgroundColor: AppColors.night,
        body: CosmicBackground(
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _finish,
                    child: const Text(
                      'Skip',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      '✺',
                      style: TextStyle(color: AppColors.gold, fontSize: 26),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      AppInfo.name,
                      style: const TextStyle(
                        fontFamily: AppTheme.serif,
                        fontSize: 30,
                        color: AppColors.gold,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'VEDIC JYOTISH',
                  style: TextStyle(
                    color: c.muted,
                    fontSize: 11,
                    letterSpacing: 4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) {
                      final s = _slides[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 260,
                                  maxHeight: 260,
                                ),
                                child: ZodiacWheel(
                                  highlightSign: i * 4,
                                  centre: Icon(
                                    s.icon,
                                    size: 40,
                                    color: AppColors.gold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 32),
                            Text(
                              s.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: AppTheme.serif,
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ivory,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              s.text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.muted,
                                fontSize: 15.5,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    _slides.length,
                    (i) => AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.all(4),
                      width: i == _page ? 26 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? AppColors.gold : Colors.white24,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: FilledButton(
                    onPressed: isLast
                        ? _finish
                        : () => _controller.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          ),
                    child: Text(isLast ? 'Begin your journey' : 'Next'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
