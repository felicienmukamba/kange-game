import 'package:equatable/equatable.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class ScoreResult extends Equatable {
  const ScoreResult({
    required this.score,
    required this.best,
    required this.newRecord,
    required this.xpGained,
    required this.coinsGained,
    required this.rank,
    required this.coins,
    required this.xp,
    required this.level,
  });

  factory ScoreResult.fromJson(Json j) => ScoreResult(
    score: j.integer('score'),
    best: j.integer('best'),
    newRecord: j.boolean('newRecord'),
    xpGained: j.integer('xpGained'),
    coinsGained: j.integer('coinsGained'),
    rank: j.integer('rank'),
    coins: j.integer('coins'),
    xp: j.integer('xp'),
    level: j.integer('level', 1),
  );

  final int score;
  final int best;
  final bool newRecord;
  final int xpGained;
  final int coinsGained;
  final int rank;
  final int coins;
  final int xp;
  final int level;

  @override
  List<Object?> get props => [score, best, newRecord, xpGained, coinsGained, rank];
}

class GameScoreEntry {
  const GameScoreEntry({required this.rank, required this.username, this.avatar, required this.level, required this.score});

  factory GameScoreEntry.fromJson(Json j) => GameScoreEntry(
    rank: j.integer('rank'),
    username: j.str('username'),
    avatar: j.strOrNull('avatar'),
    level: j.integer('level', 1),
    score: j.integer('score'),
  );

  final int rank;
  final String username;
  final String? avatar;
  final int level;
  final int score;
}

class GameStat {
  const GameStat({required this.gameId, required this.plays, required this.best});

  factory GameStat.fromJson(Json j) => GameStat(gameId: j.str('gameId'), plays: j.integer('plays'), best: j.integer('best'));

  final String gameId;
  final int plays;
  final int best;
}

class ScoresRepository {
  ScoresRepository(this._api);

  final ApiClient _api;

  Future<ScoreResult> submit({required String gameId, required int score, required int rating, required int durationMs}) async =>
      ScoreResult.fromJson(await _api.postJson('/games/scores', body: {'gameId': gameId, 'score': score, 'rating': rating, 'durationMs': durationMs}));

  Future<List<GameScoreEntry>> leaderboard(String gameId, {int limit = 20}) async =>
      (await _api.getList('/games/$gameId/leaderboard', query: {'limit': limit})).map(GameScoreEntry.fromJson).toList();

  Future<List<GameStat>> myStats() async => (await _api.getList('/games/stats/me')).map(GameStat.fromJson).toList();
}
