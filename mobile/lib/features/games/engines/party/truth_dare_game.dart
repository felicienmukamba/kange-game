import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/utils/seeded_random.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../multiplayer/domain/lockstep.dart';
import '../../domain/content.dart';
import '../board/board_widgets.dart';
import '../common/engine_widgets.dart';
import '../../../../core/services/haptics.dart';

class TruthDareState {
  const TruthDareState({
    required this.players,
    required this.seed,
    required this.totalTurns,
    this.turn = 0,
    this.played = 0,
    this.card,
    this.kind,
    this.draws = 0,
    this.scores = const {},
    this.left = const {},
  });

  final List<String> players;
  final int seed;
  final int totalTurns;
  final int turn;
  final int played;
  final String? card;

  /// 'truth' or 'dare' while a card is shown.
  final String? kind;
  final int draws;
  final Map<String, int> scores;
  final Set<String> left;

  bool get finished => played >= totalTurns;

  String get current => players[turn];
}

/// Action ou vérité (soft). Variants: `truth` (truths only), `streamer` (the chat's dares).
/// Each player gets three turns; completing the card scores 10.
class TruthDareGame extends LockstepGame<TruthDareState> {
  const TruthDareGame(super.game, this.content);

  final GameContent content;

  @override
  int get minPlayers => 1;

  @override
  int get maxPlayers => 12;

  @override
  TruthDareState initial(List<String> players, int seed) =>
      TruthDareState(players: players, seed: seed, totalTurns: players.length == 1 ? 6 : players.length * 3, scores: {for (final p in players) p: 0});

  int _nextTurn(TruthDareState s) {
    var t = s.turn;
    for (var i = 0; i < s.players.length; i++) {
      t = (t + 1) % s.players.length;
      if (!s.left.contains(s.players[t])) return t;
    }
    return t;
  }

  TruthDareState _advance(TruthDareState s, Map<String, int> scores) => TruthDareState(
    players: s.players,
    seed: s.seed,
    totalTurns: s.totalTurns,
    turn: _nextTurn(s),
    played: s.played + 1,
    draws: s.draws,
    scores: scores,
    left: s.left,
  );

  @override
  TruthDareState apply(TruthDareState s, RoomAction a) {
    if (s.finished) return s;
    if (a.type == RoomAction.left) {
      final left = {...s.left, a.sender};
      final next = TruthDareState(
        players: s.players,
        seed: s.seed,
        totalTurns: s.totalTurns,
        turn: s.turn,
        played: s.played,
        card: s.card,
        kind: s.kind,
        draws: s.draws,
        scores: s.scores,
        left: left,
      );
      return s.current == a.sender ? _advance(next, s.scores) : next;
    }
    if (a.sender != s.current) return s;
    final variant = game.cfgStr('variant');
    switch (a.type) {
      case 'choose' when s.card == null:
        var kind = a.data.str('kind') == 'dare' ? 'dare' : 'truth';
        if (variant == 'truth') kind = 'truth';
        final list = switch ((kind, variant)) {
          ('dare', 'streamer') => content.streamerDares,
          ('dare', _) => content.dares,
          _ => content.truths,
        };
        final card = SeededRandom(s.seed ^ ((s.draws + 1) * 2654435)).pick(list);
        return TruthDareState(
          players: s.players,
          seed: s.seed,
          totalTurns: s.totalTurns,
          turn: s.turn,
          played: s.played,
          card: card,
          kind: kind,
          draws: s.draws + 1,
          scores: s.scores,
          left: s.left,
        );
      case 'done' when s.card != null:
        return _advance(s, {...s.scores, a.sender: (s.scores[a.sender] ?? 0) + (s.kind == 'dare' ? 15 : 10)});
      case 'skip' when s.card != null:
        return _advance(s, s.scores);
    }
    return s;
  }

  @override
  bool isFinished(TruthDareState s) => s.finished;

  @override
  Map<String, int> scores(TruthDareState s) => s.scores;

  @override
  String? turnOf(TruthDareState s) => s.finished ? null : s.current;

  @override
  Widget buildView(BuildContext context, LockstepView<TruthDareState> view) => _TruthDareView(game: this, view: view);
}

class _TruthDareView extends StatelessWidget {
  const _TruthDareView({required this.game, required this.view});

  final TruthDareGame game;
  final LockstepView<TruthDareState> view;

  @override
  Widget build(BuildContext context) {
    final s = view.state;
    if (s.finished) {
      final ranked = ranking(s.scores);
      return EngineBody(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            const Center(child: Icon(Icons.theater_comedy_rounded, size: 56, color: AppColors.ember)),
            for (final e in ranked)
              ListTile(
                title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w800)),
                trailing: Text('${e.value} pts'),
              ),
          ],
        ),
      );
    }
    final myTurn = s.current == view.me && !view.spectator;
    final truthOnly = game.game.cfgStr('variant') == 'truth';
    return Column(
      children: [
        GameHud(score: s.scores[view.me] ?? 0, round: s.played, total: s.totalTurns),
        if (s.players.length > 1) ScoreStrip(players: s.players, scores: s.scores, highlight: s.current),
        Expanded(
          child: EngineBody(
            child: Column(
              children: [
                const Spacer(),
                Text(myTurn && !view.passAndPlay ? 'À toi !' : 'Au tour de ${s.current}', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 20),
                if (s.card == null) ...[
                  if (myTurn)
                    Row(
                      children: [
                        Expanded(
                          child: _BigChoice(
                            icon: Icons.record_voice_over_rounded,
                            label: 'Vérité',
                            color: AppColors.sky,
                            onTap: () => view.send('choose', {'kind': 'truth'}),
                          ),
                        ),
                        if (!truthOnly) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: _BigChoice(
                              icon: Icons.local_fire_department_rounded,
                              label: 'Action',
                              color: AppColors.ember,
                              onTap: () => view.send('choose', {'kind': 'dare'}),
                            ),
                          ),
                        ],
                      ],
                    )
                  else
                    const Text('⏳ Choix en cours…', style: TextStyle(color: AppColors.textMuted)),
                ] else ...[
                  Tag(s.kind == 'dare' ? 'ACTION' : 'VÉRITÉ', color: s.kind == 'dare' ? AppColors.ember : AppColors.sky, filled: true),
                  const SizedBox(height: 12),
                  PromptCard(text: s.card!),
                  const SizedBox(height: 20),
                  if (myTurn)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(onPressed: () => view.send('skip'), child: const Text('Joker')),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              Haptics.mediumImpact();
                              view.send('done');
                            },
                            child: const Text('Fait !'),
                          ),
                        ),
                      ],
                    ),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 150,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: color),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
