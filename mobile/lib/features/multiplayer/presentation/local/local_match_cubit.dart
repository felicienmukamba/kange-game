import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/json.dart';
import '../../../../core/utils/seeded_random.dart';
import '../../domain/lockstep.dart';

class LocalMatchState extends Equatable {
  const LocalMatchState({
    required this.players,
    required this.bots,
    required this.gameState,
    required this.me,
    required this.version,
    this.finished = false,
    this.scores = const {},
  });

  final List<String> players;
  final Set<String> bots;
  final Object? gameState;

  /// Who acts on this device right now.
  final String me;

  /// Bumped on every applied action (game states aren't Equatable).
  final int version;
  final bool finished;
  final Map<String, int> scores;

  @override
  List<Object?> get props => [version, me, finished];
}

/// Runs a [LockstepGame] entirely on the device: solo against bots, alone,
/// or pass & play between friends sharing the phone.
class LocalMatchCubit extends Cubit<LocalMatchState> {
  LocalMatchCubit({
    required LockstepGame<dynamic> game,
    required List<String> humans,
    int botCount = 0,
    required int seed,
    this.botDelay = const Duration(milliseconds: 650),
  }) : _game = game,
       _random = SeededRandom(seed ^ 0x5bd1e995),
       _humans = humans,
       super(_initial(game, humans, botCount, seed)) {
    _scheduleBots();
  }

  static const botNames = ['Robo', 'Néo', 'Zéphyr', 'Kibo', 'Luna'];

  final LockstepGame<dynamic> _game;
  final SeededRandom _random;
  final List<String> _humans;
  final Duration botDelay;
  int _seq = 0;
  Timer? _botTimer;

  LockstepGame<dynamic> get game => _game;

  bool get passAndPlay => _humans.length > 1;

  static LocalMatchState _initial(LockstepGame<dynamic> game, List<String> humans, int botCount, int seed) {
    final bots = [for (var i = 0; i < botCount; i++) '🤖 ${botNames[i % botNames.length]}'];
    final players = [...humans, ...bots];
    final state = game.initialErased(players, seed);
    return LocalMatchState(players: players, bots: bots.toSet(), gameState: state, me: _actor(game, state, humans) ?? humans.first, version: 0);
  }

  static String? _actor(LockstepGame<dynamic> game, Object? state, List<String> humans) {
    final actor = game.actorOfErased(state);
    return actor != null && humans.contains(actor) ? actor : null;
  }

  /// A human on this device acts.
  void act(String type, [Json data = const {}]) => _apply(state.me, type, data);

  void _apply(String sender, String type, Json data) {
    if (state.finished) return;
    final action = RoomAction(seq: ++_seq, sender: sender, type: type, data: data, serverTime: DateTime.now().millisecondsSinceEpoch);
    final next = _game.applyErased(state.gameState, action);
    final finished = _game.isFinishedErased(next);
    emit(
      LocalMatchState(
        players: state.players,
        bots: state.bots,
        gameState: next,
        // In pass & play the device follows whoever must act; solo stays on the human.
        me: passAndPlay ? (_actor(_game, next, _humans) ?? state.me) : state.me,
        version: state.version + 1,
        finished: finished,
        scores: finished ? _game.scoresErased(next) : const {},
      ),
    );
    _scheduleBots();
  }

  void _scheduleBots() {
    _botTimer?.cancel();
    if (state.finished || state.bots.isEmpty) return;
    _botTimer = Timer(botDelay, () {
      if (isClosed || state.finished) return;
      for (final bot in state.bots) {
        final move = _game.botMoveErased(state.gameState, bot, _random);
        if (move != null) {
          _apply(bot, move.$1, move.$2);
          return; // _apply reschedules for the next bot move.
        }
      }
    });
  }

  @override
  Future<void> close() {
    _botTimer?.cancel();
    return super.close();
  }
}
