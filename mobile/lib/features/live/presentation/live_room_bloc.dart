import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failure.dart';
import '../../../core/realtime/realtime_client.dart';
import '../../../core/utils/json.dart';
import '../data/live_repository.dart';

// ---------------------------------------------------------------- events

sealed class LiveRoomEvent {
  const LiveRoomEvent();
}

final class LiveRoomOpened extends LiveRoomEvent {
  const LiveRoomOpened();
}

final class LiveReactionSent extends LiveRoomEvent {
  const LiveReactionSent(this.emoji);

  final String emoji;
}

final class LiveVoted extends LiveRoomEvent {
  const LiveVoted(this.option);

  final int option;
}

final class LivePollOpened extends LiveRoomEvent {
  const LivePollOpened(this.question, this.options);

  final String question;
  final List<String> options;
}

final class LivePollClosed extends LiveRoomEvent {
  const LivePollClosed();
}

final class LiveQuizStarted extends LiveRoomEvent {
  const LiveQuizStarted(this.topic);

  final String topic;
}

final class LiveGiftSent extends LiveRoomEvent {
  const LiveGiftSent(this.amount, this.emoji);

  final int amount;
  final String emoji;
}

final class LiveEndRequested extends LiveRoomEvent {
  const LiveEndRequested();
}

final class _LiveMessage extends LiveRoomEvent {
  const _LiveMessage(this.message);

  final Json message;
}

// ---------------------------------------------------------------- state

class LiveGift {
  const LiveGift(this.from, this.amount, this.emoji);

  final String from;
  final int amount;
  final String emoji;
}

final class LiveRoomState extends Equatable {
  const LiveRoomState({
    this.session,
    this.viewers = 0,
    this.poll,
    this.myVote,
    this.quizRoomId,
    this.ended = false,
    this.loading = true,
    this.error,
    this.coins,
  });

  final LiveSession? session;
  final int viewers;
  final LivePoll? poll;
  final int? myVote;
  final String? quizRoomId;
  final bool ended;
  final bool loading;
  final String? error;

  /// Balance after the last gift, to update the profile.
  final int? coins;

  LiveRoomState copyWith({
    LiveSession? session,
    int? viewers,
    LivePoll? poll,
    int? myVote,
    bool clearVote = false,
    String? quizRoomId,
    bool? ended,
    bool? loading,
    String? error,
    int? coins,
  }) => LiveRoomState(
    session: session ?? this.session,
    viewers: viewers ?? this.viewers,
    poll: poll ?? this.poll,
    myVote: clearVote ? null : (myVote ?? this.myVote),
    quizRoomId: quizRoomId ?? this.quizRoomId,
    ended: ended ?? this.ended,
    loading: loading ?? this.loading,
    error: error,
    coins: coins ?? this.coins,
  );

  @override
  List<Object?> get props => [session, viewers, poll, myVote, quizRoomId, ended, loading, error, coins];
}

// ---------------------------------------------------------------- bloc

/// Interactive layer of a live: presence, reactions, gifts, polls, quizzes.
///
/// Reactions and gifts are high-frequency, purely visual events: they are
/// exposed as streams for the animation layer instead of state, so a burst of
/// hearts never rebuilds the page.
class LiveRoomBloc extends Bloc<LiveRoomEvent, LiveRoomState> {
  LiveRoomBloc({required LiveRepository repository, required RealtimeClient realtime, required this.room, required this.isHost})
    : _repository = repository,
      _realtime = realtime,
      super(const LiveRoomState()) {
    on<LiveRoomOpened>(_onOpened);
    on<_LiveMessage>(_onMessage);
    // Own reactions come back with everyone else's in the next server flush (≤ 500 ms).
    on<LiveReactionSent>((e, _) => _realtime.send('/app/live/$room/react', {'emoji': e.emoji}));
    on<LiveVoted>((e, emit) {
      if (state.myVote != null) return;
      emit(state.copyWith(myVote: e.option));
      _realtime.send('/app/live/$room/vote', {'option': e.option});
    });
    on<LivePollOpened>((e, _) => _realtime.send('/app/live/$room/poll', {'question': e.question, 'options': e.options}));
    on<LivePollClosed>((_, _) => _realtime.send('/app/live/$room/poll/close'));
    on<LiveQuizStarted>((e, _) => _realtime.send('/app/live/$room/quiz', {'topic': e.topic}));
    on<LiveGiftSent>(_onGift);
    on<LiveEndRequested>(_onEnd);
  }

  final LiveRepository _repository;
  final RealtimeClient _realtime;
  final String room;
  final bool isHost;
  final _reactions = StreamController<String>.broadcast();
  final _gifts = StreamController<LiveGift>.broadcast();
  RealtimeSubscription? _topic;
  RealtimeSubscription? _private;
  StreamSubscription<ConnectionStatus>? _reconnect;

  /// Each emoji to animate (aggregated by the server, own taps included).
  Stream<String> get reactions => _reactions.stream;

  Stream<LiveGift> get gifts => _gifts.stream;

  Future<void> _onOpened(LiveRoomOpened event, Emitter<LiveRoomState> emit) async {
    _topic = _realtime.subscribe('/topic/live/$room', (m) => add(_LiveMessage(m)));
    _private = _realtime.subscribe('/user/queue/live', (m) => add(_LiveMessage(m)));
    void join() => _realtime.send('/app/live/$room/join');
    join();
    _reconnect = _realtime.statusChanges.where((s) => s == ConnectionStatus.connected).skip(_realtime.isConnected ? 0 : 1).listen((_) => join());
    try {
      final session = await _repository.live(room);
      emit(state.copyWith(session: session, viewers: session.viewers, poll: session.poll, quizRoomId: session.quizRoomId, loading: false));
    } on Failure catch (f) {
      emit(state.copyWith(loading: false, ended: f is ServerFailure && f.statusCode == 404, error: f.message));
    }
  }

  void _onMessage(_LiveMessage event, Emitter<LiveRoomState> emit) {
    final m = event.message;
    switch (m.str('type')) {
      case 'STATE':
        final s = LiveSession.fromJson(m.obj('live'));
        if (s.room != room) return;
        emit(state.copyWith(session: s, viewers: s.viewers, poll: s.poll, quizRoomId: s.quizRoomId, loading: false));
      case 'VIEWERS':
        emit(state.copyWith(viewers: m.integer('count')));
      case 'REACTIONS':
        // Cap the burst so thousands of reactions don't flood the animation layer.
        var budget = 30;
        for (final e in m.intMap('counts').entries) {
          for (var i = 0; i < e.value && budget > 0; i++, budget--) {
            _reactions.add(e.key);
          }
        }
      case 'GIFT':
        _gifts.add(LiveGift(m.str('from'), m.integer('amount'), m.str('emoji', '🎁')));
      case 'POLL':
        final poll = LivePoll.fromJson(m.obj('poll'));
        final isNew = poll.id != state.poll?.id;
        emit(state.copyWith(poll: poll, clearVote: isNew));
      case 'QUIZ':
        emit(state.copyWith(quizRoomId: m.str('roomId')));
      case 'ENDED':
        if (m.strOrNull('room') == null || m.str('room') == room) emit(state.copyWith(ended: true));
    }
  }

  Future<void> _onGift(LiveGiftSent event, Emitter<LiveRoomState> emit) async {
    try {
      final coins = await _repository.gift(room, amount: event.amount, emoji: event.emoji);
      emit(state.copyWith(coins: coins));
    } on Failure catch (f) {
      emit(state.copyWith(error: f.message));
    }
  }

  Future<void> _onEnd(LiveEndRequested event, Emitter<LiveRoomState> emit) async {
    try {
      await _repository.endLive();
    } on Failure {
      // The live also ends server-side when the host disconnects.
    }
    emit(state.copyWith(ended: true));
  }

  @override
  Future<void> close() async {
    _realtime.send('/app/live/$room/leave');
    await _reconnect?.cancel();
    _topic?.cancel();
    _private?.cancel();
    await _reactions.close();
    await _gifts.close();
    return super.close();
  }
}
