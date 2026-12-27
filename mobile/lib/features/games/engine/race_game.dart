import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/json.dart';
import '../../multiplayer/domain/lockstep.dart';
import '../domain/content.dart';
import 'game_run.dart';

class RaceState {
  const RaceState({required this.players, required this.seed, this.results = const {}, this.left = const {}});

  final List<String> players;
  final int seed;

  /// player → (score, rating)
  final Map<String, (int, int)> results;
  final Set<String> left;

  bool get finished => players.every((p) => results.containsKey(p) || left.contains(p));
}

/// Turns any solo engine into an online race: every player plays the same
/// seeded run at the same time and the scores are compared at the end.
class RaceGame extends LockstepGame<RaceState> {
  const RaceGame(super.game, {required this.content, required this.solo});

  final GameContent content;
  final Widget Function(GameRun run) solo;

  @override
  int get maxPlayers => 50;

  @override
  RaceState initial(List<String> players, int seed) => RaceState(players: players, seed: seed);

  @override
  RaceState apply(RaceState s, RoomAction a) {
    if (!s.players.contains(a.sender) || s.results.containsKey(a.sender)) return s;
    if (a.type == RoomAction.left) return RaceState(players: s.players, seed: s.seed, results: s.results, left: {...s.left, a.sender});
    if (a.type != 'score') return s;
    final result = (a.data.integer('score').clamp(0, 100000000), a.data.integer('rating').clamp(0, 100));
    return RaceState(players: s.players, seed: s.seed, results: {...s.results, a.sender: result}, left: s.left);
  }

  @override
  bool isFinished(RaceState s) => s.finished;

  @override
  Map<String, int> scores(RaceState s) => {for (final p in s.players) p: s.results[p]?.$1 ?? 0};

  @override
  Widget buildView(BuildContext context, LockstepView<RaceState> view) {
    final s = view.state;
    final playing = !view.spectator && !s.results.containsKey(view.me) && !s.left.contains(view.me);
    if (playing) {
      return Column(
        children: [
          _RaceTicker(state: s),
          Expanded(
            child: KeyedSubtree(
              key: ValueKey('race-${s.seed}'),
              child: solo(
                GameRun(game: game, seed: s.seed, content: content, isRace: true, onFinish: (o) => view.send('score', {'score': o.score, 'rating': o.rating})),
              ),
            ),
          ),
        ],
      );
    }
    final ranked = ranking(scores(s));
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(child: Text(s.finished ? '🏁' : '⏳', style: const TextStyle(fontSize: 56))),
        Center(
          child: Text(
            s.finished ? 'Course terminée !' : 'En attente des autres joueurs (${s.results.length}/${s.players.length - s.left.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < ranked.length; i++)
          ListTile(
            leading: Text(
              s.results.containsKey(ranked[i].key) ? const ['🥇', '🥈', '🥉'].elementAtOrNull(i) ?? '${i + 1}.' : '⏳',
              style: const TextStyle(fontSize: 22),
            ),
            title: Text(ranked[i].key, style: TextStyle(fontWeight: ranked[i].key == view.me ? FontWeight.w900 : FontWeight.w600)),
            trailing: Text(s.results.containsKey(ranked[i].key) ? '${ranked[i].value}' : 'en jeu…'),
          ),
      ],
    );
  }
}

class _RaceTicker extends StatelessWidget {
  const _RaceTicker({required this.state});

  final RaceState state;

  @override
  Widget build(BuildContext context) {
    if (state.results.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)),
      child: Text(
        '🏁 Déjà fini : ${state.results.entries.map((e) => '${e.key} (${e.value.$1})').join(' · ')}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
    );
  }
}
