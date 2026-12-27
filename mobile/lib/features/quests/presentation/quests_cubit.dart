import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failure.dart';
import '../data/quest_repository.dart';

class QuestsState extends Equatable {
  const QuestsState({this.board, this.loading = true, this.busy, this.error, this.lastReward});

  final QuestBoard? board;
  final bool loading;

  /// Quest id (or 'daily') being claimed.
  final String? busy;
  final String? error;

  /// Coins just collected, for a celebratory message.
  final int? lastReward;

  @override
  List<Object?> get props => [board, loading, busy, error, lastReward];
}

/// Daily quests and login bonus. Provided app-wide so the home screen and the
/// navigation badge share it.
class QuestsCubit extends Cubit<QuestsState> {
  QuestsCubit(this._repository, {this.onCoins}) : super(const QuestsState());

  final QuestRepository _repository;

  /// New balance after a claim (to update the profile).
  final void Function(int coins)? onCoins;

  Future<void> load() async {
    try {
      emit(QuestsState(board: await _repository.board(), loading: false));
    } on Failure catch (f) {
      emit(QuestsState(board: state.board, loading: false, error: f.message));
    }
  }

  Future<void> claim(Quest quest) => _claim(quest.id, () => _repository.claim(quest.id), quest.reward);

  Future<void> claimDailyBonus() => _claim('daily', _repository.claimDailyBonus, state.board?.dailyBonusAmount ?? 0);

  Future<void> _claim(String id, Future<QuestBoard> Function() call, int reward) async {
    if (state.busy != null) return;
    emit(QuestsState(board: state.board, loading: false, busy: id));
    try {
      final board = await call();
      onCoins?.call(board.coins);
      emit(QuestsState(board: board, loading: false, lastReward: reward));
    } on Failure catch (f) {
      emit(QuestsState(board: state.board, loading: false, error: f.message));
    }
  }
}
