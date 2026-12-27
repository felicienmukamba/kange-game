import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failure.dart';
import '../../games/engine/game_run.dart';
import '../data/scores_repository.dart';

enum PlayStatus { playing, submitting, done }

class PlayState extends Equatable {
  const PlayState({this.status = PlayStatus.playing, this.outcome, this.result, this.error, this.attempt = 0});

  final PlayStatus status;
  final GameOutcome? outcome;
  final ScoreResult? result;

  /// Saving failed (offline…): the outcome is still shown, without rewards.
  final String? error;

  /// Incremented on replay so the engine restarts with a fresh seed.
  final int attempt;

  @override
  List<Object?> get props => [status, outcome, result, error, attempt];
}

/// Tracks one solo session: playing → submitting the score → result.
class PlayCubit extends Cubit<PlayState> {
  PlayCubit({required this.gameId, required ScoresRepository scores, this.onRewarded}) : _scores = scores, super(const PlayState());

  final String gameId;
  final ScoresRepository _scores;

  /// Lets the app update the visible balance / XP right away.
  final void Function(ScoreResult result)? onRewarded;
  final _clock = Stopwatch()..start();

  Future<void> finish(GameOutcome outcome) async {
    if (state.status != PlayStatus.playing) return;
    final duration = _clock.elapsedMilliseconds;
    emit(PlayState(status: PlayStatus.submitting, outcome: outcome, attempt: state.attempt));
    try {
      final result = await _scores.submit(gameId: gameId, score: outcome.score, rating: outcome.rating, durationMs: duration);
      onRewarded?.call(result);
      emit(PlayState(status: PlayStatus.done, outcome: outcome, result: result, attempt: state.attempt));
    } on Failure catch (f) {
      emit(PlayState(status: PlayStatus.done, outcome: outcome, error: f.message, attempt: state.attempt));
    }
  }

  void replay() {
    _clock
      ..reset()
      ..start();
    emit(PlayState(attempt: state.attempt + 1));
  }
}
