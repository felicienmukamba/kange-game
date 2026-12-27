import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../games/engine/game_run.dart';
import '../../domain/lockstep.dart';
import 'local_match_cubit.dart';

/// Renders a [LocalMatchCubit]'s game and reports the outcome for [me] once finished.
class LocalMatchView extends StatefulWidget {
  const LocalMatchView({super.key, required this.me, this.onFinished});

  /// The device owner (used to compute the solo outcome).
  final String me;
  final ValueChanged<GameOutcome>? onFinished;

  @override
  State<LocalMatchView> createState() => _LocalMatchViewState();
}

class _LocalMatchViewState extends State<LocalMatchView> {
  bool _reported = false;

  GameOutcome _outcomeFor(LocalMatchState s) {
    final ranked = ranking(s.scores);
    final mine = s.scores[widget.me] ?? 0;
    final best = ranked.isEmpty ? 0 : ranked.first.value;
    final tied = ranked.where((e) => e.value == best).length > 1;
    final solo = s.players.length == 1;
    final won = solo || (mine == best && !tied && best > 0);
    final draw = !solo && tied && mine == best;
    return GameOutcome(
      score: mine,
      rating: solo ? mine.clamp(0, 100) : (won ? 100 : (draw ? 60 : 35)),
      won: won,
      summary: solo
          ? '$mine points'
          : won
          ? 'Victoire contre ${s.players.where((p) => p != widget.me).join(', ')} !'
          : (draw ? 'Match nul' : 'Défaite… revanche ?'),
      details: [for (final e in ranked) '${e.key} : ${e.value}'],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LocalMatchCubit, LocalMatchState>(
      listenWhen: (a, b) => !a.finished && b.finished,
      listener: (context, s) {
        if (_reported || widget.onFinished == null) return;
        _reported = true;
        // Let the final move be visible for a moment.
        Future<void>.delayed(const Duration(milliseconds: 1400), () {
          if (mounted) widget.onFinished!(_outcomeFor(s));
        });
      },
      builder: (context, s) {
        final cubit = context.read<LocalMatchCubit>();
        return cubit.game.render(
          context,
          state: s.gameState,
          me: s.me,
          players: s.players,
          passAndPlay: cubit.passAndPlay,
          send: (type, [data = const {}]) => cubit.act(type, data),
        );
      },
    );
  }
}
