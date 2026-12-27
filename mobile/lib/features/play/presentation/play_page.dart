import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di.dart';
import '../../../core/error/failure.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../catalog/domain/catalog.dart';
import '../../catalog/presentation/catalog_cubit.dart';
import '../../games/data/content_repository.dart';
import '../../games/domain/content.dart';
import '../../games/engine/engine_registry.dart';
import '../../games/engine/game_run.dart';
import '../../multiplayer/presentation/local/local_match_cubit.dart';
import '../../multiplayer/presentation/local/local_match_view.dart';
import '../../social/data/social_repository.dart';
import '../data/scores_repository.dart';
import 'play_cubit.dart';
import 'widgets/result_view.dart';

/// Solo session of a catalogue game: the solo engine, or the board / party rules
/// against bots (or alone). Ends with the result screen and rewards.
class PlayPage extends StatefulWidget {
  const PlayPage({super.key, required this.gameId});

  final String gameId;

  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  late final Future<GameContent> _content = sl<ContentRepository>().load();
  late final PlayCubit _play = PlayCubit(
    gameId: widget.gameId,
    scores: sl<ScoresRepository>(),
    onRewarded: (r) => context.read<AuthBloc>().add(AuthStatsPatched(coins: r.coins, xp: r.xp, level: r.level)),
  );
  int _bots = 1;
  final _seeds = <int, int>{};
  bool _botsChosen = false;

  @override
  void dispose() {
    unawaited(_play.close());
    super.dispose();
  }

  Future<bool> _confirmExit() async {
    if (_play.state.status != PlayStatus.playing) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitter la partie ?'),
        content: const Text('Ta progression sur cette partie sera perdue.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Continuer')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Quitter')),
        ],
      ),
    );
    return leave ?? false;
  }

  Future<void> _share(GameDefinition game, GameOutcome outcome) async {
    try {
      await sl<SocialRepository>().publish('🎮 ${outcome.summary ?? '${outcome.score} points'} sur « ${game.title} » ! Qui me bat ? #Kange #${game.id}');
      if (mounted) showSnack(context, 'Partagé dans le fil');
    } on Failure catch (f) {
      if (mounted) showSnack(context, f.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.select((CatalogCubit c) => c.state.catalog);
    final game = catalog?.byId(widget.gameId);
    return BlocProvider.value(
      value: _play,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (await _confirmExit() && context.mounted) context.pop();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(game?.title ?? 'Partie', maxLines: 1, overflow: TextOverflow.ellipsis),
            leading: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () async {
                if (await _confirmExit() && context.mounted) context.pop();
              },
            ),
          ),
          body: SafeArea(
            top: false,
            child: game == null
                ? const LoadingView()
                : FutureBuilder<GameContent>(
                    future: _content,
                    builder: (context, snap) {
                      if (snap.hasError) return ErrorView(message: (snap.error as Failure?)?.message ?? 'Erreur de chargement');
                      if (!snap.hasData) return const LoadingView(message: 'Préparation du jeu…');
                      return BlocBuilder<PlayCubit, PlayState>(
                        builder: (context, state) {
                          final outcome = state.outcome;
                          if (outcome != null) {
                            final spec = EngineRegistry.of(game.engine);
                            return ResultView(
                              title: game.title,
                              outcome: outcome,
                              result: state.result,
                              submitting: state.status == PlayStatus.submitting,
                              error: state.error,
                              onReplay: _play.replay,
                              onOnline: spec.modes.contains(PlayMode.online) ? () => context.pushReplacement('/games/${game.id}') : null,
                              onShare: () => _share(game, outcome),
                              onExit: () => context.pop(),
                            );
                          }
                          return KeyedSubtree(key: ValueKey(state.attempt), child: _engine(context, game, snap.data!, state.attempt));
                        },
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Widget _engine(BuildContext context, GameDefinition game, GameContent content, int attempt) {
    final spec = EngineRegistry.of(game.engine);
    // One seed per attempt so rebuilds never reshuffle a game in progress.
    final seed = _seeds.putIfAbsent(attempt, () => Random().nextInt(0x7FFFFFFF));
    final solo = spec.solo;
    if (solo != null) {
      return solo(GameRun(game: game, seed: seed, content: content, onFinish: _play.finish));
    }
    final rules = spec.lockstep?.call(game, content);
    if (rules == null) return const EmptyView(icon: Icons.block_rounded, title: 'Mode solo indisponible', message: 'Ce jeu se joue depuis une autre page.');

    // Games with up to 4 seats let the player pick how many bots to face.
    if (rules.supportsBots && rules.maxPlayers > 2 && !_botsChosen) {
      return _BotPicker(
        max: rules.maxPlayers - 1,
        value: _bots,
        onChanged: (v) => setState(() => _bots = v),
        onStart: () => setState(() => _botsChosen = true),
      );
    }
    final me = context.read<AuthBloc>().state.user?.username ?? 'Moi';
    final bots = rules.supportsBots ? (rules.maxPlayers > 2 ? _bots : rules.minPlayers - 1) : 0;
    return BlocProvider(
      create: (_) => LocalMatchCubit(game: rules, humans: [me], botCount: max(0, bots), seed: seed),
      child: LocalMatchView(me: me, onFinished: _play.finish),
    );
  }
}

class _BotPicker extends StatelessWidget {
  const _BotPicker({required this.max, required this.value, required this.onChanged, required this.onStart});

  final int max;
  final int value;
  final ValueChanged<int> onChanged;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🤖', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 12),
          Text('Combien d\'adversaires IA ?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            segments: [for (var i = 1; i <= max; i++) ButtonSegment(value: i, label: Text('$i'))],
            selected: {value},
            onSelectionChanged: (s) => onChanged(s.first),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: onStart, child: const Text('Commencer')),
        ],
      ),
    );
  }
}
