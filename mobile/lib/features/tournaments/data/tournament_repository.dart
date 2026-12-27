import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class Tournament {
  const Tournament({
    required this.id,
    required this.title,
    required this.type,
    required this.status,
    required this.topic,
    required this.prizePool,
    required this.participants,
    required this.maxParticipants,
    required this.joined,
    this.startsAt,
    required this.roomId,
  });

  factory Tournament.fromJson(Json j) => Tournament(
    id: j.integer('id'),
    title: j.str('title'),
    type: j.str('type'),
    status: j.str('status'),
    topic: j.str('topic', 'culture'),
    prizePool: j.integer('prizePool'),
    participants: j.integer('participants'),
    maxParticipants: j.integer('maxParticipants'),
    joined: j.boolean('joined'),
    startsAt: j.date('startsAt'),
    roomId: j.str('roomId'),
  );

  final int id;
  final String title;
  final String type;
  final String status;
  final String topic;
  final int prizePool;
  final int participants;
  final int maxParticipants;
  final bool joined;
  final DateTime? startsAt;

  /// Quiz room where the tournament is played.
  final String roomId;

  String get statusLabel => switch (status) {
    'ONGOING' => 'En cours',
    'COMPLETED' => 'Terminé',
    _ => 'À venir',
  };
}

class TournamentRepository {
  TournamentRepository(this._api);

  final ApiClient _api;

  Future<List<Tournament>> list() async => (await _api.getList('/tournaments')).map(Tournament.fromJson).toList();

  Future<Tournament> join(int id) async => Tournament.fromJson(await _api.postJson('/tournaments/$id/join'));
}
