import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/realtime/realtime_client.dart';
import '../../../../core/utils/json.dart';
import '../../data/room_channel.dart';
import '../../data/room_repository.dart';
import '../../domain/lockstep.dart';

// ---------------------------------------------------------------- events

sealed class RoomEvent {
  const RoomEvent();
}

final class RoomStartPressed extends RoomEvent {
  const RoomStartPressed();
}

final class RoomActionSent extends RoomEvent {
  const RoomActionSent(this.type, this.data);

  final String type;
  final Json data;
}

final class _RoomMessage extends RoomEvent {
  const _RoomMessage(this.message);

  final Json message;
}

final class _RoomConnection extends RoomEvent {
  const _RoomConnection(this.connected);

  final bool connected;
}

// ---------------------------------------------------------------- state

enum RoomPhase { joining, lobby, playing, finished, error }

final class RoomState extends Equatable {
  const RoomState({
    this.phase = RoomPhase.joining,
    this.room,
    this.gameState,
    this.version = 0,
    this.scores = const {},
    this.winner,
    this.error,
    this.connected = true,
  });

  final RoomPhase phase;
  final RoomInfo? room;
  final Object? gameState;

  /// Bumped whenever [gameState] changes (rules states aren't Equatable).
  final int version;
  final Map<String, int> scores;
  final String? winner;
  final String? error;
  final bool connected;

  RoomState copyWith({
    RoomPhase? phase,
    RoomInfo? room,
    Object? gameState,
    bool clearGame = false,
    int? version,
    Map<String, int>? scores,
    String? winner,
    String? error,
    bool? connected,
  }) => RoomState(
    phase: phase ?? this.phase,
    room: room ?? this.room,
    gameState: clearGame ? null : (gameState ?? this.gameState),
    version: version ?? this.version,
    scores: scores ?? this.scores,
    winner: winner ?? this.winner,
    error: error,
    connected: connected ?? this.connected,
  );

  @override
  List<Object?> get props => [phase, room?.status, room?.members, room?.host, room?.matchId, version, scores, winner, error, connected];
}

// ---------------------------------------------------------------- bloc

/// Online match over a [RoomTransport] using deterministic lockstep:
/// the server orders actions, every client replays them with the same rules.
class RoomBloc extends Bloc<RoomEvent, RoomState> {
  RoomBloc({required RoomTransport channel, required this.game, required this.me, required String gameId}) : _channel = channel, super(const RoomState()) {
    on<RoomStartPressed>((_, _) => _channel.start());
    on<RoomActionSent>((e, _) => _channel.action(e.type, e.data));
    on<_RoomMessage>(_onMessage);
    on<_RoomConnection>((e, emit) => emit(state.copyWith(connected: e.connected)));

    _messages = _channel.messages.listen((m) => add(_RoomMessage(m)));
    _connection = _channel.connection.listen((s) => add(_RoomConnection(s == ConnectionStatus.connected)));
    _channel.open(gameId: gameId, maxPlayers: game.maxPlayers);
  }

  final RoomTransport _channel;
  final LockstepGame<dynamic> game;
  final String me;
  late final StreamSubscription<Json> _messages;
  late final StreamSubscription<ConnectionStatus> _connection;

  int _lastSeq = 0;
  final Map<int, RoomAction> _pending = {};
  int _reportedMatch = -1;

  String get roomId => _channel.roomId;

  bool get isHost => state.room?.host == me;

  bool get isPlayer => state.room?.players.contains(me) ?? false;

  void _onMessage(_RoomMessage event, Emitter<RoomState> emit) {
    final m = event.message;
    switch (m.str('type')) {
      case 'SYNC':
        final room = RoomInfo.fromJson(m.obj('room'));
        // The private queue is shared by every room: ignore another room's sync.
        if (room.id != roomId) return;
        if (room.playing) {
          var gs = game.initialErased(room.players, room.seed);
          _lastSeq = 0;
          for (final a in m.objList('log').map(RoomAction.fromJson)) {
            gs = game.applyErased(gs, a);
            _lastSeq = a.seq;
          }
          gs = _drain(gs);
          _emitGame(emit, room, gs);
        } else {
          _pending.clear();
          emit(state.copyWith(room: room, phase: state.phase == RoomPhase.finished ? RoomPhase.finished : RoomPhase.lobby));
        }
      case 'ROOM':
        final room = RoomInfo.fromJson(m.obj('room'));
        var phase = state.phase;
        if (phase == RoomPhase.joining) phase = room.playing ? RoomPhase.joining : RoomPhase.lobby;
        emit(state.copyWith(room: room, phase: phase));
      case 'START':
        final room = RoomInfo.fromJson(m.obj('room'));
        _lastSeq = 0;
        final gs = _drain(game.initialErased(room.players, room.seed));
        emit(state.copyWith(scores: const {}, winner: ''));
        _emitGame(emit, room, gs);
      case 'ACTION':
        final action = RoomAction.fromJson(m.obj('action'));
        if (state.gameState == null || action.seq > _lastSeq + 1) {
          _pending[action.seq] = action;
          // A gap means we missed something: ask the server for a full SYNC.
          if (state.gameState != null && _pending.length > 3) _channel.resync();
          return;
        }
        if (action.seq <= _lastSeq) return;
        var gs = game.applyErased(state.gameState, action);
        _lastSeq = action.seq;
        gs = _drain(gs);
        _emitGame(emit, state.room!, gs);
      case 'FINISHED':
        emit(
          state.copyWith(
            phase: RoomPhase.finished,
            room: m.objOrNull('room') == null ? null : RoomInfo.fromJson(m.obj('room')),
            scores: m.intMap('scores'),
            winner: m.str('winner'),
          ),
        );
      case 'ERROR':
        emit(state.copyWith(error: m.str('message'), phase: state.room == null ? RoomPhase.error : null));
    }
  }

  /// Applies buffered actions that are now in sequence.
  Object? _drain(Object? gs) {
    var current = gs;
    while (_pending.containsKey(_lastSeq + 1)) {
      final a = _pending.remove(_lastSeq + 1)!;
      current = game.applyErased(current, a);
      _lastSeq = a.seq;
    }
    _pending.removeWhere((seq, _) => seq <= _lastSeq);
    return current;
  }

  void _emitGame(Emitter<RoomState> emit, RoomInfo room, Object? gs) {
    final finished = game.isFinishedErased(gs);
    final scores = game.scoresErased(gs);
    if (finished && room.host == me && _reportedMatch != room.matchId) {
      _reportedMatch = room.matchId;
      _channel.finish(scores);
    }
    emit(
      state.copyWith(
        room: room,
        gameState: gs,
        version: state.version + 1,
        phase: finished ? RoomPhase.finished : RoomPhase.playing,
        scores: finished ? scores : const {},
      ),
    );
  }

  void send(String type, [Json data = const {}]) => add(RoomActionSent(type, data));

  @override
  Future<void> close() async {
    await _messages.cancel();
    await _connection.cancel();
    _channel.close();
    return super.close();
  }
}
