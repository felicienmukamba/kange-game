import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/brand.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/pages/auth_page.dart';
import '../features/catalog/presentation/pages/category_page.dart';
import '../features/catalog/presentation/pages/game_detail_page.dart';
import '../features/catalog/presentation/pages/games_page.dart';
import '../features/creator/presentation/creator_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/leaderboard/presentation/leaderboard_page.dart';
import '../features/live/presentation/pages/go_live_page.dart';
import '../features/live/presentation/pages/live_page.dart';
import '../features/live/presentation/pages/live_room_page.dart';
import '../features/marketplace/presentation/marketplace_page.dart';
import '../features/multiplayer/presentation/local/local_party_page.dart';
import '../features/multiplayer/presentation/online/online_room_page.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/play/presentation/play_page.dart';
import '../features/profile/presentation/legal_page.dart';
import '../features/profile/presentation/profile_page.dart';
import '../features/profile/presentation/public_profile_page.dart';
import '../features/profile/presentation/settings_page.dart';
import '../features/quests/presentation/quests_page.dart';
import '../features/quiz_room/presentation/quiz_room_page.dart';
import '../features/social/presentation/feed_page.dart';
import '../features/tournaments/presentation/tournaments_page.dart';
import 'shell.dart';

/// Turns a stream into a [Listenable] so the router re-runs its redirect.
class _StreamListenable extends ChangeNotifier {
  _StreamListenable(Stream<Object?> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<Object?> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

GoRouter createRouter(AuthBloc auth) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _StreamListenable(auth.stream.map((s) => s.status).distinct()),
    redirect: (context, state) {
      final status = auth.state.status;
      final loc = state.matchedLocation;
      // Terms and privacy stay readable whatever the session state.
      if (loc.startsWith('/legal/')) return null;
      if (status == AuthStatus.unknown) return loc == '/splash' ? null : '/splash';
      if (status == AuthStatus.unauthenticated) {
        if (!OnboardingStore.seen) return loc == '/welcome' ? null : '/welcome';
        return loc == '/auth' ? null : '/auth';
      }
      if (loc == '/auth' || loc == '/splash' || loc == '/welcome') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const _Splash()),
      GoRoute(path: '/welcome', builder: (_, _) => const OnboardingPage()),
      GoRoute(path: '/auth', builder: (_, _) => const AuthPage()),
      GoRoute(path: '/legal/terms', builder: (_, _) => const LegalPage(privacy: false)),
      GoRoute(path: '/legal/privacy', builder: (_, _) => const LegalPage(privacy: true)),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/home', builder: (_, _) => const HomePage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/games', builder: (_, _) => const GamesPage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/live', builder: (_, _) => const LivePage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/social', builder: (_, _) => const FeedPage())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/profile', builder: (_, _) => const ProfilePage())],
          ),
        ],
      ),
      GoRoute(
        path: '/categories/:id',
        builder: (_, s) => CategoryPage(categoryId: int.tryParse(s.pathParameters['id']!) ?? 0),
      ),
      GoRoute(
        path: '/games/:id',
        builder: (_, s) => GameDetailPage(gameId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/play/:id',
        builder: (_, s) => PlayPage(gameId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/play/:id/local',
        builder: (_, s) => LocalPartyPage(gameId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/room/:roomId',
        builder: (_, s) => OnlineRoomPage(
          roomId: s.pathParameters['roomId']!,
          gameId: s.uri.queryParameters['game'] ?? s.pathParameters['roomId']!.split('-').take(2).join('-'),
        ),
      ),
      GoRoute(
        path: '/quiz/:roomId',
        builder: (_, s) => QuizRoomPage(roomId: s.pathParameters['roomId']!),
      ),
      GoRoute(
        path: '/live/go',
        builder: (_, s) => GoLivePage(initialTitle: s.uri.queryParameters['title']),
      ),
      GoRoute(
        path: '/live/:room',
        builder: (_, s) => LiveRoomPage(room: s.pathParameters['room']!, isHost: s.uri.queryParameters['host'] == '1'),
      ),
      GoRoute(
        path: '/users/:username',
        builder: (_, s) => PublicProfilePage(username: s.pathParameters['username']!),
      ),
      GoRoute(path: '/leaderboard', builder: (_, _) => const LeaderboardPage()),
      GoRoute(path: '/marketplace', builder: (_, _) => const MarketplacePage()),
      GoRoute(path: '/tournaments', builder: (_, _) => const TournamentsPage()),
      GoRoute(path: '/creator', builder: (_, _) => const CreatorPage()),
      GoRoute(path: '/quests', builder: (_, _) => const QuestsPage()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
    ],
  );
}

/// Launch screen while the stored session is checked: the mark on ink,
/// matching the native splash.
class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandMark(size: 88),
          SizedBox(height: 28),
          SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
    ),
  );
}
