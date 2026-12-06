import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../features/account/account_screen.dart';
import '../../features/account/sign_in_screen.dart';
import '../../features/call/call_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/home_shell.dart';
import '../../features/kundli/kundli_screen.dart';
import '../../features/milan/milan_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/panchang/panchang_screen.dart';
import '../../features/profile_form/profile_form_screen.dart';
import '../../features/profiles/profiles_screen.dart';

abstract final class Routes {
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const kundli = '/kundli';
  static const chat = '/chat';
  static const profiles = '/profiles';
  static const more = '/more';
  static const newProfile = '/profile/new';
  static const panchang = '/panchang';
  static const milan = '/milan';
  static const signIn = '/signin';
  static const account = '/account';
  static const call = '/call';
  static String editProfile(String id) => '/profile/$id/edit';
}

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects when onboarding state changes.
  final refresh = ValueNotifier(0);
  ref.listen(settingsProvider.select((s) => s.onboardingDone), (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final done = ref.read(settingsProvider).onboardingDone;
      final atOnboarding = state.matchedLocation == Routes.onboarding;
      if (!done && !atOnboarding) return Routes.onboarding;
      if (done && atOnboarding) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: Routes.newProfile,
        builder: (_, state) =>
            ProfileFormScreen(isFirstProfile: state.uri.queryParameters['first'] == '1'),
      ),
      GoRoute(path: Routes.panchang, builder: (_, _) => const PanchangScreen()),
      GoRoute(path: Routes.milan, builder: (_, _) => const MilanScreen()),
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(path: Routes.account, builder: (_, _) => const AccountScreen()),
      GoRoute(path: Routes.call, builder: (_, _) => const CallScreen()),
      GoRoute(
        path: '/profile/:id/edit',
        builder: (_, state) => ProfileFormScreen(profileId: state.pathParameters['id']),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          _branch(Routes.home, const HomeScreen()),
          _branch(Routes.kundli, const KundliScreen()),
          _branch(Routes.chat, const ChatScreen()),
          _branch(Routes.profiles, const ProfilesScreen()),
          _branch(Routes.more, const MoreScreen()),
        ],
      ),
    ],
  );
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
      routes: [GoRoute(path: path, builder: (_, _) => screen)],
    );
