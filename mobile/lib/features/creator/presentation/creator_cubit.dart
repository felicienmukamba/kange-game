import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failure.dart';
import '../data/challenge_repository.dart';

class CreatorState extends Equatable {
  const CreatorState({
    this.title = '',
    this.topic = 'culture',
    this.prizePool = 0,
    this.maxPlayers = 20,
    this.questions = const [],
    this.generating = false,
    this.publishing = false,
    this.aiEnabled = false,
    this.created,
    this.error,
  });

  final String title;
  final String topic;
  final int prizePool;
  final int maxPlayers;
  final List<ChallengeQuestion> questions;
  final bool generating;
  final bool publishing;
  final bool aiEnabled;
  final ChallengeSummary? created;
  final String? error;

  bool get canPublish => title.trim().length >= 3 && questions.isNotEmpty && !publishing;

  CreatorState copyWith({
    String? title,
    String? topic,
    int? prizePool,
    int? maxPlayers,
    List<ChallengeQuestion>? questions,
    bool? generating,
    bool? publishing,
    bool? aiEnabled,
    ChallengeSummary? created,
    String? error,
  }) => CreatorState(
    title: title ?? this.title,
    topic: topic ?? this.topic,
    prizePool: prizePool ?? this.prizePool,
    maxPlayers: maxPlayers ?? this.maxPlayers,
    questions: questions ?? this.questions,
    generating: generating ?? this.generating,
    publishing: publishing ?? this.publishing,
    aiEnabled: aiEnabled ?? this.aiEnabled,
    created: created ?? this.created,
    error: error,
  );

  @override
  List<Object?> get props => [title, topic, prizePool, maxPlayers, questions, generating, publishing, aiEnabled, created, error];
}

/// Builds a custom quiz challenge: questions from the AI (or the server's
/// French bank), hand-edited, then published with an escrowed prize pool.
class CreatorCubit extends Cubit<CreatorState> {
  CreatorCubit(this._repository) : super(const CreatorState());

  final ChallengeRepository _repository;

  Future<void> init() async {
    try {
      emit(state.copyWith(aiEnabled: await _repository.aiEnabled()));
    } on Failure {
      // AI status is informative only.
    }
  }

  void setTitle(String v) => emit(state.copyWith(title: v));

  void setTopic(String v) => emit(state.copyWith(topic: v));

  void setPrize(int v) => emit(state.copyWith(prizePool: v.clamp(0, 1000000)));

  void setMaxPlayers(int v) => emit(state.copyWith(maxPlayers: v.clamp(2, 500)));

  Future<void> generate(int count) async {
    emit(state.copyWith(generating: true));
    try {
      final generated = await _repository.generate(state.topic, count);
      emit(state.copyWith(questions: [...state.questions, ...generated].take(20).toList(), generating: false));
    } on Failure catch (f) {
      emit(state.copyWith(generating: false, error: f.message));
    }
  }

  void upsertQuestion(ChallengeQuestion q, [int? index]) {
    final list = List.of(state.questions);
    if (index == null) {
      if (list.length >= 20) return;
      list.add(q);
    } else {
      list[index] = q;
    }
    emit(state.copyWith(questions: list));
  }

  void removeQuestion(int index) => emit(state.copyWith(questions: List.of(state.questions)..removeAt(index)));

  Future<void> publish() async {
    if (!state.canPublish) return;
    emit(state.copyWith(publishing: true));
    try {
      final created = await _repository.create(
        title: state.title.trim(),
        topic: state.topic,
        prizePool: state.prizePool,
        maxPlayers: state.maxPlayers,
        questions: state.questions,
      );
      emit(state.copyWith(publishing: false, created: created));
    } on Failure catch (f) {
      emit(state.copyWith(publishing: false, error: f.message));
    }
  }
}
