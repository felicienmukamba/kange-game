import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class RoomInfo {
  const RoomInfo({
    required this.id,
    required this.gameId,
    this.host,
    required this.status,
    required this.members,
    required this.players,
    required this.maxPlayers,
    required this.seed,
    required this.matchId,
  });

  factory RoomInfo.fromJson(Json j) => RoomInfo(
    id: j.str('id'),
    gameId: j.str('gameId'),
    host: j.strOrNull('host'),
    status: j.str('status', 'LOBBY'),
    members: j.strList('members'),
    players: j.strList('players'),
    maxPlayers: j.integer('maxPlayers', 8),
    seed: j.integer('seed'),
    matchId: j.integer('matchId'),
  );

  final String id;
  final String gameId;
  final String? host;
  final String status;
  final List<String> members;
  final List<String> players;
  final int maxPlayers;
  final int seed;
  final int matchId;

  bool get playing => status == 'PLAYING';
}

class RoomRepository {
  RoomRepository(this._api);

  final ApiClient _api;

  Future<List<RoomInfo>> openRooms({String? gameId}) async => (await _api.getList('/rooms', query: {'gameId': ?gameId})).map(RoomInfo.fromJson).toList();

  Future<String> quickMatch(String gameId) async => (await _api.postJson('/rooms/quick-match', body: {'gameId': gameId})).str('roomId');
}
