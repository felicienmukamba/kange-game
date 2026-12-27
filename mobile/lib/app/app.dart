import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import '../core/config/env.dart';
import '../core/realtime/realtime_client.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/catalog/presentation/catalog_cubit.dart';
import '../features/games/data/content_repository.dart';
import '../features/quests/data/quest_repository.dart';
import '../features/quests/presentation/quests_cubit.dart';
import 'di.dart';
import 'router.dart';

class KangeApp extends StatefulWidget {
  const KangeApp({super.key});

  @override
  State<KangeApp> createState() => _KangeAppState();
}

class _KangeAppState extends State<KangeApp> {
  late final AuthBloc _auth = AuthBloc(sl<AuthRepository>())..add(const AuthStarted());
  late final CatalogCubit _catalog = CatalogCubit(sl())..load();
  late final QuestsCubit _quests = QuestsCubit(sl<QuestRepository>(), onCoins: (c) => _auth.add(AuthStatsPatched(coins: c)));
  late final GoRouter _router = createRouter(_auth);

  @override
  void initState() {
    super.initState();
    // Warm the game content in the background so the first game opens instantly.
    sl<ContentRepository>().load().ignore();
  }

  @override
  void dispose() {
    _router.dispose();
    _auth.close();
    _catalog.close();
    _quests.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _auth),
        BlocProvider.value(value: _catalog),
        BlocProvider.value(value: _quests),
      ],
      child: BlocListener<AuthBloc, AuthState>(
        listenWhen: (a, b) => a.status != b.status,
        listener: (context, state) {
          final realtime = sl<RealtimeClient>();
          if (state.status == AuthStatus.authenticated) {
            realtime.connect();
            _quests.load();
          } else if (state.status == AuthStatus.unauthenticated) {
            realtime.disconnect();
          }
        },
        child: MaterialApp.router(
          title: Env.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _router,
        ),
      ),
    );
  }
}
