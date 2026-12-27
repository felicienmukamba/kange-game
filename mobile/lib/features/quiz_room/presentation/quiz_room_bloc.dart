import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/realtime/realtime_client.dart';
import '../../../core/realtime/server_clock.dart';
import '../../../core/utils/json.dart';

class QuizQuestion extends Equatable {
  const QuizQuestion({required this.id, required this.text, required this.options, required this.timeLimit, required this.index, required this.total});

  factory QuizQuestion.fromJson(Json j) => QuizQuestion(
    id: j.str('id'),
    text: j.str('question'),
    options: j.strList('options'),
    timeLimit: j.integer('timeLimit', 15),
    index: j.integer('index'),
    total: j.integer('total'),
  );

  final String id;
  final String text;
  final List<String> options;
  final int timeLimit;
  final int index;
  final int total;

  @override
  List<Object?> get props => [id];
}

enum QuizPhase { connecting, lobby, question, reveal, finished }

class QuizRoomState extends Equatable {
  const QuizRoomState({
    this.phase = QuizPhase.connecting,
    this.title = 'Quiz',
    this.host = '',
    this.players = const [],
    this.scores = const {},
    this.totalQuestions = 0,
    this.question,
    this.endsAt = 0,
    this.myAnswer,
    this.correctIndex,
    this.lastPoints,
    this.lastCorrect,
  });

  final QuizPhase phase;
  final String title;
  final String host;
  final List<String> players;
  final Map<String, int> scores;
  final int totalQuestions;
  final QuizQuestion? question;

  /// Server deadline of the current question (epoch ms, server clock).
  final int endsAt;
  final int? myAnswer;
  final int? correctIndex;
  final int? lastPoints;
  final bool? lastCorrect;

  QuizRoomState copyWith({
    QuizPhase? phase,
    String? title,
    String? host,
    List<String>? players,
    Map<String, int>? scores,
    int? totalQuestions,
    QuizQuestion? question,
    int? endsAt,
    int? myAnswer,
    bool clearAnswer = false,
    int? correctIndex,
    bool clearCorrect = false,
    int? lastPoints,
    bool? lastCorrect,
  }) => QuizRoomState(
    phase: phase ?? this.phase,
    title: title ?? this.title,
    host: host ?? this.host,
    players: players ?? this.players,
    scores: scores ?? this.scores,
    totalQuestions: totalQuestions ?? this.totalQuestions,
    question: question ?? this.question,
    endsAt: endsAt ?? this.endsAt,
    myAnswer: clearAnswer ? null : (myAnswer ?? this.myAnswer),
    correctIndex: clearCorrect ? null : (correctIndex ?? this.correctIndex),
    lastPoints: clearAnswer ? null : (lastPoints ?? this.lastPoints),
    lastCorrect: clearAnswer ? null : (lastCorrect ?? this.lastCorrect),
  );

  @override
  List<Object?> get props => [phase, title, host, players, scores, question, endsAt, myAnswer, correctIndex, lastPoints];
}

sealed class QuizRoomEvent {
  const QuizRoomEvent();
}

final class QuizStartPressed extends QuizRoomEvent {
  const QuizStartPressed();
}

final class QuizAnswered extends QuizRoomEvent {
  const QuizAnswered(this.index);

  final int index;
}

final class _QuizMessage extends QuizRoomEvent {
  const _QuizMessage(this.message);

  final Json message;
}

/// A server-authoritative quiz room (backend `GameSessionService`): the client
/// never sees the answer before the reveal and only sends its choice.
class QuizRoomBloc extends Bloc<QuizRoomEvent, QuizRoomState> {
  QuizRoomBloc({required RealtimeClient realtime, required this.roomId}) : _realtime = realtime, super(const QuizRoomState()) {
    on<QuizStartPressed>((_, _) => _realtime.send('/app/game/$roomId/start'));
    on<QuizAnswered>(_onAnswer);
    on<_QuizMessage>(_onMessage);

    _topic = _realtime.subscribe('/topic/game/$roomId', (m) => add(_QuizMessage(m)));
    _private = _realtime.subscribe('/user/queue/game', (m) => add(_QuizMessage(m)));
    _realtime.send('/app/game/$roomId/join');
    _reconnect = _realtime.statusChanges
        .where((s) => s == ConnectionStatus.connected)
        .skip(_realtime.isConnected ? 0 : 1)
        .listen((_) => _realtime.send('/app/game/$roomId/join'));
  }

  final RealtimeClient _realtime;
  final String roomId;
  late final RealtimeSubscription _topic;
  late final RealtimeSubscription _private;
  late final StreamSubscription<ConnectionStatus> _reconnect;

  ServerClock get clock => _realtime.clock;

  void _onAnswer(QuizAnswered event, Emitter<QuizRoomState> emit) {
    if (state.phase != QuizPhase.question || state.myAnswer != null) return;
    emit(state.copyWith(myAnswer: event.index));
    _realtime.send('/app/game/$roomId/answer', {'answerIndex': event.index});
  }

  void _onMessage(_QuizMessage event, Emitter<QuizRoomState> emit) {
    final m = event.message;
    switch (m.str('type')) {
      case 'LOBBY':
        final status = m.str('status');
        emit(
          state.copyWith(
            title: m.str('title', state.title),
            host: m.str('host'),
            players: m.strList('players'),
            scores: m.intMap('scores'),
            totalQuestions: m.integer('totalQuestions'),
            phase: state.phase == QuizPhase.connecting ? (status == 'ACTIVE' ? QuizPhase.question : QuizPhase.lobby) : null,
          ),
        );
      case 'QUESTION':
        final question = QuizQuestion.fromJson(m.obj('data'));
        if (question.id == state.question?.id && state.phase == QuizPhase.question) return;
        emit(state.copyWith(phase: QuizPhase.question, question: question, endsAt: m.integer('endsAt'), clearAnswer: true, clearCorrect: true));
      case 'CORRECT' || 'WRONG':
        emit(state.copyWith(lastPoints: m.integer('points'), lastCorrect: m.str('type') == 'CORRECT'));
      case 'REVEAL':
        emit(state.copyWith(phase: QuizPhase.reveal, correctIndex: m.integer('correctAnswerIndex'), scores: m.intMap('scores')));
      case 'FINISHED':
        emit(state.copyWith(phase: QuizPhase.finished, scores: m.intMap('scores')));
    }
  }

  @override
  Future<void> close() async {
    _realtime.send('/app/game/$roomId/leave');
    await _reconnect.cancel();
    _topic.cancel();
    _private.cancel();
    return super.close();
  }
}
