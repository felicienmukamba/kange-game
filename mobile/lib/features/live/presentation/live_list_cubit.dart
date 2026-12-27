import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failure.dart';
import '../data/live_repository.dart';

class LiveListState extends Equatable {
  const LiveListState({this.lives = const [], this.loading = true, this.error});

  final List<LiveSession> lives;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [lives, loading, error];
}

/// Lives directory, refreshed every 20 s while someone is looking at it.
class LiveListCubit extends Cubit<LiveListState> {
  LiveListCubit(this._repository) : super(const LiveListState());

  final LiveRepository _repository;
  Timer? _timer;

  Future<void> start() async {
    await refresh();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => refresh());
  }

  Future<void> refresh() async {
    try {
      final lives = await _repository.lives();
      if (!isClosed) emit(LiveListState(lives: lives, loading: false));
    } on Failure catch (f) {
      if (!isClosed) emit(LiveListState(lives: state.lives, loading: false, error: f.message));
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
