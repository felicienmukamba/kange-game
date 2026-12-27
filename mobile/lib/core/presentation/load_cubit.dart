import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../error/failure.dart';

/// State of a screen that shows one remote resource.
class LoadState<T> extends Equatable {
  const LoadState({this.data, this.loading = true, this.error});

  final T? data;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [data, loading, error];
}

/// Generic "fetch and show" Cubit for read-mostly screens (leaderboards,
/// tournaments, profiles…), so each feature doesn't repeat the same boilerplate.
class LoadCubit<T> extends Cubit<LoadState<T>> {
  LoadCubit(this._fetch) : super(LoadState<T>());

  final Future<T> Function() _fetch;

  Future<void> load() async {
    emit(LoadState<T>(data: state.data, loading: state.data == null));
    try {
      emit(LoadState<T>(data: await _fetch(), loading: false));
    } on Failure catch (f) {
      emit(LoadState<T>(data: state.data, loading: false, error: f.message));
    }
  }

  /// Replaces the data locally after a mutation the caller already performed.
  void replace(T data) => emit(LoadState<T>(data: data, loading: false));
}
