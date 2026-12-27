import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class ChallengeQuestion {
  const ChallengeQuestion({required this.question, required this.options, required this.answer, this.timeLimit = 15});

  factory ChallengeQuestion.fromJson(Json j) => ChallengeQuestion(
    question: j.str('question'),
    options: j.strList('options'),
    answer: j.integer('correctAnswerIndex'),
    timeLimit: j.integer('timeLimit', 15),
  );

  final String question;
  final List<String> options;
  final int answer;
  final int timeLimit;

  Json toJson() => {'question': question, 'options': options, 'correctAnswerIndex': answer, 'timeLimit': timeLimit};
}

class ChallengeSummary {
  const ChallengeSummary({
    required this.id,
    required this.title,
    required this.topic,
    required this.creator,
    required this.prizePool,
    required this.maxPlayers,
    required this.questionCount,
    this.prizeWinner,
    required this.roomId,
    required this.playersInRoom,
    required this.roomStatus,
  });

  factory ChallengeSummary.fromJson(Json j) => ChallengeSummary(
    id: j.integer('id'),
    title: j.str('title'),
    topic: j.str('topic'),
    creator: j.str('creator'),
    prizePool: j.integer('prizePool'),
    maxPlayers: j.integer('maxPlayers'),
    questionCount: j.integer('questionCount', j.list('questions').length),
    prizeWinner: j.strOrNull('prizeWinner'),
    roomId: j.str('roomId', 'challenge-${j.integer('id')}'),
    playersInRoom: j.integer('playersInRoom'),
    roomStatus: j.str('roomStatus', 'IDLE'),
  );

  final int id;
  final String title;
  final String topic;
  final String creator;
  final int prizePool;
  final int maxPlayers;
  final int questionCount;
  final String? prizeWinner;
  final String roomId;
  final int playersInRoom;
  final String roomStatus;
}

class ChallengeRepository {
  ChallengeRepository(this._api);

  final ApiClient _api;

  Future<List<ChallengeSummary>> publicChallenges() async => (await _api.getList('/challenges')).map(ChallengeSummary.fromJson).toList();

  Future<List<ChallengeSummary>> mine() async => (await _api.getList('/challenges/my')).map(ChallengeSummary.fromJson).toList();

  Future<bool> aiEnabled() async => (await _api.getJson('/ai/status')).boolean('aiEnabled');

  /// AI questions when the server has a model, otherwise its French question bank.
  Future<List<ChallengeQuestion>> generate(String topic, int count) async =>
      (await _api.getList('/ai/generate-quiz', query: {'topic': topic, 'count': count})).map(ChallengeQuestion.fromJson).toList();

  Future<ChallengeSummary> create({
    required String title,
    required String topic,
    required int prizePool,
    required int maxPlayers,
    required List<ChallengeQuestion> questions,
  }) async => ChallengeSummary.fromJson(
    await _api.postJson(
      '/challenges',
      body: {
        'title': title,
        'topic': topic,
        'prizePool': prizePool,
        'maxPlayers': maxPlayers,
        'questionCount': questions.length,
        'questions': [for (final q in questions) q.toJson()],
      },
    ),
  );
}
