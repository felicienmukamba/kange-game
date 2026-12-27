import 'package:get_it/get_it.dart';

import '../core/config/env.dart';
import '../core/network/api_client.dart';
import '../core/network/token_storage.dart';
import '../core/realtime/realtime_client.dart';
import '../features/auth/data/auth_repository_impl.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/catalog/data/catalog_repository.dart';
import '../features/creator/data/challenge_repository.dart';
import '../features/games/data/content_repository.dart';
import '../features/leaderboard/data/leaderboard_repository.dart';
import '../features/live/data/live_repository.dart';
import '../features/marketplace/data/marketplace_repository.dart';
import '../features/multiplayer/data/room_repository.dart';
import '../features/play/data/scores_repository.dart';
import '../features/quests/data/quest_repository.dart';
import '../features/social/data/social_repository.dart';
import '../features/tournaments/data/tournament_repository.dart';

/// Service locator. Only the composition root (this file, the router and
/// top-level pages creating BLoCs) reads from it; widgets get BLoCs from context.
final sl = GetIt.instance;

void configureDependencies({TokenStorage? tokenStorage}) {
  if (sl.isRegistered<ApiClient>()) return;
  sl
    ..registerLazySingleton<TokenStorage>(() => tokenStorage ?? SecureTokenStorage())
    ..registerLazySingleton(
      () => ApiClient(baseUrl: Env.apiUrl, tokens: sl()),
      dispose: (c) => c.dispose(),
    )
    ..registerLazySingleton(
      () => RealtimeClient(url: Env.wsUrl, tokens: sl()),
      dispose: (c) => c.dispose(),
    )
    ..registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(sl(), sl()))
    ..registerLazySingleton(CatalogRepository.new)
    ..registerLazySingleton(ContentRepository.new)
    ..registerLazySingleton(() => ScoresRepository(sl()))
    ..registerLazySingleton(() => SocialRepository(sl()))
    ..registerLazySingleton(() => LeaderboardRepository(sl()))
    ..registerLazySingleton(() => MarketplaceRepository(sl()))
    ..registerLazySingleton(() => TournamentRepository(sl()))
    ..registerLazySingleton(() => QuestRepository(sl()))
    ..registerLazySingleton(() => ChallengeRepository(sl()))
    ..registerLazySingleton(() => LiveRepository(sl()))
    ..registerLazySingleton(() => RoomRepository(sl()));
}
