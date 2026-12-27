import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/utils/seeded_random.dart';
import '../../../multiplayer/domain/lockstep.dart';
import '../../domain/content.dart';
import '../board/board_widgets.dart';
import '../common/engine_widgets.dart';
import '../../../../core/services/haptics.dart';

enum PollMode {
  /// Just for fun: everyone scores for taking part.
  plain,

  /// Points for agreeing with the majority.
  majority,

  /// The host reveals the right outcome; correct predictors score.
  prediction,

  /// Options carry personality traits; a profile is computed at the end.
  personality,
}

class PollState {
  const PollState({
    required this.players,
    required this.items,
    required this.mode,
    this.round = 0,
    this.votes = const {},
    this.revealed = false,
    this.resolved,
    this.scores = const {},
    this.traits = const {},
    this.left = const {},
  });

  final List<String> players;
  final List<PollItem> items;
  final PollMode mode;
  final int round;
  final Map<String, int> votes;
  final bool revealed;

  /// Prediction mode: the option the host confirmed.
  final int? resolved;
  final Map<String, int> scores;

  /// Personality mode: player → trait → count.
  final Map<String, Map<String, int>> traits;
  final Set<String> left;

  String get host => players.firstWhere((p) => !left.contains(p), orElse: () => players.first);

  List<String> get active => [
    for (final p in players)
      if (!left.contains(p)) p,
  ];

  bool get finished => round >= items.length;

  PollItem get item => items[round];

  PollState copyWith({
    int? round,
    Map<String, int>? votes,
    bool? revealed,
    int? resolved,
    bool clearResolved = false,
    Map<String, int>? scores,
    Map<String, Map<String, int>>? traits,
    Set<String>? left,
  }) => PollState(
    players: players,
    items: items,
    mode: mode,
    round: round ?? this.round,
    votes: votes ?? this.votes,
    revealed: revealed ?? this.revealed,
    resolved: clearResolved ? null : (resolved ?? this.resolved),
    scores: scores ?? this.scores,
    traits: traits ?? this.traits,
    left: left ?? this.left,
  );
}

/// Votes, dilemmas, hot takes, debates, predictions and personality tests.
/// The first player hosts: reveals, confirms predictions and moves on.
/// Works alone (personal poll), in pass & play and online.
class PollGame extends LockstepGame<PollState> {
  const PollGame(super.game, this.content);

  final GameContent content;

  static const rounds = 5;

  @override
  int get minPlayers => 1;

  @override
  int get maxPlayers => 50;

  PollMode get mode {
    final pack = game.cfgStr('pack');
    return switch (pack) {
      'majorite' => PollMode.majority,
      'predictions' => PollMode.prediction,
      'personnalite' => PollMode.personality,
      _ => PollMode.plain,
    };
  }

  @override
  PollState initial(List<String> players, int seed) {
    final pool = List.of(content.pollPack(game.cfgStr('pack')));
    final m = mode;
    if (m != PollMode.personality) SeededRandom(seed).shuffle(pool);
    final items = m == PollMode.personality ? pool : pool.take(rounds).toList();
    return PollState(players: players, items: items, mode: m, scores: {for (final p in players) p: 0});
  }

  static (String label, String? trait) option(String raw) {
    final i = raw.lastIndexOf('|');
    return i < 0 ? (raw, null) : (raw.substring(0, i), raw.substring(i + 1));
  }

  PollState _reveal(PollState s) {
    final scores = Map.of(s.scores);
    final traits = {for (final e in s.traits.entries) e.key: Map.of(e.value)};
    switch (s.mode) {
      case PollMode.plain:
        for (final p in s.votes.keys) {
          scores[p] = (scores[p] ?? 0) + 5;
        }
      case PollMode.majority:
        final counts = <int, int>{};
        for (final v in s.votes.values) {
          counts[v] = (counts[v] ?? 0) + 1;
        }
        final top = counts.values.fold<int>(0, (a, b) => a > b ? a : b);
        for (final e in s.votes.entries) {
          if (counts[e.value] == top) scores[e.key] = (scores[e.key] ?? 0) + 10;
        }
      case PollMode.personality:
        for (final e in s.votes.entries) {
          final trait = option(s.item.options[e.value]).$2;
          if (trait == null) continue;
          final t = traits.putIfAbsent(e.key, () => {});
          t[trait] = (t[trait] ?? 0) + 1;
          scores[e.key] = (scores[e.key] ?? 0) + 5;
        }
      case PollMode.prediction:
        break;
    }
    return s.copyWith(revealed: true, scores: scores, traits: traits);
  }

  @override
  PollState apply(PollState s, RoomAction a) {
    if (s.finished) return s;
    if (a.type == RoomAction.left) {
      final next = s.copyWith(left: {...s.left, a.sender});
      if (!next.revealed && next.active.every(next.votes.containsKey) && next.votes.isNotEmpty) return _reveal(next);
      return next;
    }
    if (!s.players.contains(a.sender)) return s;
    switch (a.type) {
      case 'vote':
        final o = a.data.integer('o', -1);
        if (s.revealed || s.votes.containsKey(a.sender) || o < 0 || o >= s.item.options.length) return s;
        final next = s.copyWith(votes: {...s.votes, a.sender: o});
        return next.active.every(next.votes.containsKey) ? _reveal(next) : next;
      case 'reveal' when a.sender == s.host && !s.revealed && s.votes.isNotEmpty:
        return _reveal(s);
      case 'resolve' when a.sender == s.host && s.revealed && s.mode == PollMode.prediction && s.resolved == null:
        final o = a.data.integer('o', -1);
        if (o < 0 || o >= s.item.options.length) return s;
        final scores = Map.of(s.scores);
        for (final e in s.votes.entries) {
          if (e.value == o) scores[e.key] = (scores[e.key] ?? 0) + 15;
        }
        return s.copyWith(resolved: o, scores: scores);
      case 'next' when a.sender == s.host && s.revealed && (s.mode != PollMode.prediction || s.resolved != null):
        return s.copyWith(round: s.round + 1, votes: const {}, revealed: false, clearResolved: true);
    }
    return s;
  }

  @override
  bool isFinished(PollState s) => s.finished;

  @override
  Map<String, int> scores(PollState s) => s.scores;

  @override
  String? actorOf(PollState s) {
    if (s.finished) return null;
    if (!s.revealed) return s.active.firstWhere((p) => !s.votes.containsKey(p), orElse: () => s.host);
    return s.host;
  }

  /// The dominant personality trait of [player].
  String? dominantTrait(PollState s, String player) {
    final t = s.traits[player];
    if (t == null || t.isEmpty) return null;
    return (t.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }

  @override
  (String, Json)? botMove(PollState s, String bot, SeededRandom random) {
    if (s.finished || s.revealed || s.votes.containsKey(bot)) return null;
    return ('vote', {'o': random.nextInt(s.item.options.length)});
  }

  @override
  Widget buildView(BuildContext context, LockstepView<PollState> view) => _PollView(game: this, view: view);
}

class _PollView extends StatelessWidget {
  const _PollView({required this.game, required this.view});

  final PollGame game;
  final LockstepView<PollState> view;

  @override
  Widget build(BuildContext context) {
    final s = view.state;
    if (s.finished) return _summary(context, s);
    final item = s.item;
    final myVote = s.votes[view.me];
    final isHost = view.me == s.host;
    final total = s.votes.length;
    return Column(
      children: [
        GameHud(score: s.scores[view.me] ?? 0, round: s.round, total: s.items.length),
        if (s.players.length > 1) ScoreStrip(players: s.active, scores: s.scores, highlight: view.passAndPlay ? view.me : null),
        Expanded(
          child: EngineBody(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                PromptCard(text: item.question),
                if (view.passAndPlay && !s.revealed)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Center(
                      child: Text('${view.me}, vote en secret', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    ),
                  ),
                const SizedBox(height: 14),
                for (var i = 0; i < item.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: s.revealed
                        ? _ResultBar(
                            label: PollGame.option(item.options[i]).$1,
                            count: s.votes.values.where((v) => v == i).length,
                            total: total,
                            mine: myVote == i,
                            correct: s.resolved == i,
                            voters: [
                              for (final e in s.votes.entries)
                                if (e.value == i) e.key,
                            ],
                          )
                        : AnswerButton(
                            label: PollGame.option(item.options[i]).$1,
                            state: myVote == null ? AnswerState.idle : (myVote == i ? AnswerState.selected : AnswerState.disabled),
                            onTap: view.spectator || myVote != null
                                ? null
                                : () {
                                    Haptics.selectionClick();
                                    view.send('vote', {'o': i});
                                  },
                          ),
                  ),
                const SizedBox(height: 6),
                if (!s.revealed)
                  Center(
                    child: Text('Votes : $total / ${s.active.length}', style: const TextStyle(color: AppColors.textMuted)),
                  ),
                if (isHost && !view.spectator) ...[
                  if (!s.revealed && total > 0 && total < s.active.length)
                    OutlinedButton(onPressed: () => view.send('reveal'), child: const Text('Révéler maintenant')),
                  if (s.revealed && s.mode == PollMode.prediction && s.resolved == null) ...[
                    const Text(
                      'Quel était le bon résultat ?',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (var i = 0; i < item.options.length; i++)
                          ActionChip(label: Text(PollGame.option(item.options[i]).$1), onPressed: () => view.send('resolve', {'o': i})),
                      ],
                    ),
                  ],
                  if (s.revealed && (s.mode != PollMode.prediction || s.resolved != null))
                    FilledButton(onPressed: () => view.send('next'), child: Text(s.round + 1 >= s.items.length ? 'Voir le résultat' : 'Question suivante')),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _summary(BuildContext context, PollState s) {
    final ranked = ranking(s.scores);
    return EngineBody(
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        children: [
          const Center(child: Icon(Icons.how_to_vote_rounded, size: 56, color: AppColors.sky)),
          const SizedBox(height: 8),
          if (s.mode == PollMode.personality)
            for (final p in s.active)
              Builder(
                builder: (context) {
                  final trait = game.dominantTrait(s, p);
                  final result = trait == null ? null : game.content.personalityResults[trait];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PromptCard(text: result == null ? '$p : profil mystère' : '$p — ${result.$1}\n\n${result.$2}', fontSize: 16),
                  );
                },
              )
          else
            for (final e in ranked)
              ListTile(
                leading: Icon(
                  e == ranked.first ? Icons.emoji_events_rounded : Icons.military_tech_outlined,
                  color: e == ranked.first ? AppColors.gold : AppColors.textMuted,
                ),
                title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w800)),
                trailing: Text('${e.value} pts', style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
        ],
      ),
    );
  }
}

class _ResultBar extends StatelessWidget {
  const _ResultBar({required this.label, required this.count, required this.total, required this.mine, required this.correct, required this.voters});

  final String label;
  final int count;
  final int total;
  final bool mine;
  final bool correct;
  final List<String> voters;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : count / total;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: correct ? AppColors.success : (mine ? AppColors.volt : AppColors.line), width: correct || mine ? 2 : 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          children: [
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: ratio,
                child: Container(color: (correct ? AppColors.success : AppColors.volt).withValues(alpha: 0.3)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${correct ? '' : ''}$label', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                      Text('${(ratio * 100).round()} %', style: const TextStyle(fontWeight: FontWeight.w900)),
                    ],
                  ),
                  if (voters.isNotEmpty && voters.length <= 8) Text(voters.join(', '), style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
