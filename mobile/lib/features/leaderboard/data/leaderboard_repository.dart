import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.rank,
    required this.username,
    this.avatar,
    required this.score,
    required this.level,
    required this.wins,
    required this.gamesPlayed,
  });

  factory LeaderboardEntry.fromJson(Json j) => LeaderboardEntry(
    rank: j.integer('rank'),
    username: j.str('username'),
    avatar: j.strOrNull('avatar'),
    score: j.integer('score'),
    level: j.integer('level', 1),
    wins: j.integer('wins'),
    gamesPlayed: j.integer('gamesPlayed'),
  );

  final int rank;
  final String username;
  final String? avatar;
  final int score;
  final int level;
  final int wins;
  final int gamesPlayed;
}

class PublicProfile {
  const PublicProfile({
    required this.username,
    required this.role,
    this.avatar,
    this.bio,
    required this.level,
    required this.xp,
    required this.gamesPlayed,
    required this.wins,
    required this.rank,
    this.createdAt,
  });

  factory PublicProfile.fromJson(Json j) => PublicProfile(
    username: j.str('username'),
    role: j.str('role', 'PLAYER'),
    avatar: j.strOrNull('avatar'),
    bio: j.strOrNull('bio'),
    level: j.integer('level', 1),
    xp: j.integer('xp'),
    gamesPlayed: j.integer('gamesPlayed'),
    wins: j.integer('wins'),
    rank: j.integer('rank'),
    createdAt: j.date('createdAt'),
  );

  final String username;
  final String role;
  final String? avatar;
  final String? bio;
  final int level;
  final int xp;
  final int gamesPlayed;
  final int wins;
  final int rank;
  final DateTime? createdAt;
}

class LeaderboardRepository {
  LeaderboardRepository(this._api);

  final ApiClient _api;

  Future<List<LeaderboardEntry>> global({int limit = 50}) async =>
      (await _api.getList('/leaderboard/global', query: {'limit': limit})).map(LeaderboardEntry.fromJson).toList();

  Future<int> myRank() async => (await _api.getJson('/leaderboard/me')).integer('rank');

  Future<PublicProfile> profile(String username) async => PublicProfile.fromJson(await _api.getJson('/users/$username'));
}
