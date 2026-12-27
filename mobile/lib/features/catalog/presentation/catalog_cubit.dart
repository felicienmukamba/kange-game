import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failure.dart';
import '../../../core/utils/text_utils.dart';
import '../../games/engine/engine_registry.dart';
import '../data/catalog_repository.dart';
import '../domain/catalog.dart';

enum CatalogFilter {
  all('Tout', Icons.apps_rounded),
  solo('Solo', Icons.person_rounded),
  multiplayer('En ligne', Icons.public_rounded),
  local('Entre amis', Icons.groups_rounded),
  live('Live', Icons.sensors_rounded),
  board('Plateau', Icons.castle_rounded),
  arcade('Arcade', Icons.sports_esports_rounded),
  quiz('Quiz', Icons.quiz_rounded);

  const CatalogFilter(this.label, this.icon);

  final String label;
  final IconData icon;

  static const _board = {'tic_tac_toe', 'connect_four', 'checkers', 'chess', 'ludo', 'cards', 'rps'};
  static const _arcade = {'snake', 'flappy', 'runner', 'dodge', 'stack', 'tilt', 'shake', 'aim', 'tap_battle', 'reaction', 'timing'};
  static const _quiz = {'quiz', 'true_false', 'guess', 'pixel_reveal'};

  bool accepts(GameDefinition g) {
    final modes = EngineRegistry.modesFor(g);
    return switch (this) {
      all => true,
      solo => modes.contains(PlayMode.solo),
      multiplayer => modes.contains(PlayMode.online),
      local => modes.contains(PlayMode.local),
      live => modes.contains(PlayMode.live),
      board => _board.contains(g.engine),
      arcade => _arcade.contains(g.engine),
      quiz => _quiz.contains(g.engine),
    };
  }
}

enum CatalogStatus { loading, ready, error }

class CatalogState extends Equatable {
  const CatalogState({
    this.status = CatalogStatus.loading,
    this.catalog,
    this.query = '',
    this.filter = CatalogFilter.all,
    this.results = const [],
    this.error,
  });

  final CatalogStatus status;
  final Catalog? catalog;
  final String query;
  final CatalogFilter filter;

  /// Games matching [query] and [filter] (only meaningful when [searching]).
  final List<GameDefinition> results;
  final String? error;

  bool get searching => query.trim().isNotEmpty || filter != CatalogFilter.all;

  CatalogState copyWith({CatalogStatus? status, Catalog? catalog, String? query, CatalogFilter? filter, List<GameDefinition>? results, String? error}) =>
      CatalogState(
        status: status ?? this.status,
        catalog: catalog ?? this.catalog,
        query: query ?? this.query,
        filter: filter ?? this.filter,
        results: results ?? this.results,
        error: error,
      );

  @override
  List<Object?> get props => [status, catalog == null, query, filter, results, error];
}

/// The 1000 challenges, shared app-wide (home, catalogue, game pages).
class CatalogCubit extends Cubit<CatalogState> {
  CatalogCubit(this._repository) : super(const CatalogState());

  final CatalogRepository _repository;

  /// Normalised search keys, built once.
  final Map<String, String> _searchIndex = {};

  Future<void> load() async {
    if (state.catalog != null) return;
    emit(state.copyWith(status: CatalogStatus.loading));
    try {
      final catalog = await _repository.load();
      for (final g in catalog.games) {
        final category = catalog.category(g.categoryId)?.name ?? '';
        _searchIndex[g.id] = '${normalizeAnswer(g.title)} ${normalizeAnswer(category)} ${EngineRegistry.of(g.engine).name.toLowerCase()}';
      }
      emit(state.copyWith(status: CatalogStatus.ready, catalog: catalog));
    } on Failure catch (f) {
      emit(state.copyWith(status: CatalogStatus.error, error: f.message));
    }
  }

  void search(String query) => _refresh(query: query);

  void setFilter(CatalogFilter filter) => _refresh(filter: filter);

  void _refresh({String? query, CatalogFilter? filter}) {
    final catalog = state.catalog;
    if (catalog == null) return;
    final q = normalizeAnswer(query ?? state.query);
    final f = filter ?? state.filter;
    final results = catalog.games.where((g) => f.accepts(g) && (q.isEmpty || (_searchIndex[g.id] ?? '').replaceAll(' ', '').contains(q))).toList();
    emit(state.copyWith(query: query, filter: f, results: results));
  }
}
