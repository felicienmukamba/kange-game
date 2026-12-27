import 'package:equatable/equatable.dart';

import '../../../core/network/api_client.dart';
import '../../../core/utils/json.dart';

class LivePoll extends Equatable {
  const LivePoll({required this.id, required this.question, required this.options, required this.votes, required this.open});

  factory LivePoll.fromJson(Json j) => LivePoll(
    id: j.str('id'),
    question: j.str('question'),
    options: j.strList('options'),
    votes: j.list('votes').map((v) => v is num ? v.toInt() : 0).toList(),
    open: j.boolean('open'),
  );

  final String id;
  final String question;
  final List<String> options;
  final List<int> votes;
  final bool open;

  int get total => votes.fold(0, (a, b) => a + b);

  @override
  List<Object?> get props => [id, votes, open];
}

class LiveSession extends Equatable {
  const LiveSession({
    required this.room,
    required this.host,
    this.hostAvatar,
    required this.title,
    required this.category,
    required this.viewers,
    this.startedAt,
    this.quizRoomId,
    this.poll,
  });

  factory LiveSession.fromJson(Json j) => LiveSession(
    room: j.str('room'),
    host: j.str('host'),
    hostAvatar: j.strOrNull('hostAvatar'),
    title: j.str('title'),
    category: j.str('category', 'Jeux'),
    viewers: j.integer('viewers'),
    startedAt: j.date('startedAt'),
    quizRoomId: j.strOrNull('quizRoomId'),
    poll: j.objOrNull('poll') == null ? null : LivePoll.fromJson(j.obj('poll')),
  );

  final String room;
  final String host;
  final String? hostAvatar;
  final String title;
  final String category;
  final int viewers;
  final DateTime? startedAt;
  final String? quizRoomId;
  final LivePoll? poll;

  @override
  List<Object?> get props => [room, viewers, title, quizRoomId, poll];
}

class StreamConfig {
  const StreamConfig({required this.enabled, required this.url});

  final bool enabled;
  final String url;
}

class LiveRepository {
  LiveRepository(this._api);

  final ApiClient _api;

  Future<List<LiveSession>> lives() async => (await _api.getList('/stream/live')).map(LiveSession.fromJson).toList();

  Future<LiveSession> live(String room) async => LiveSession.fromJson(await _api.getJson('/stream/live/$room'));

  Future<LiveSession> goLive({required String title, String? category}) async =>
      LiveSession.fromJson(await _api.postJson('/stream/live', body: {'title': title, 'category': ?category}));

  Future<void> endLive() => _api.delete('/stream/live');

  /// Returns the sender's new coin balance.
  Future<int> gift(String room, {required int amount, String emoji = '🎁'}) async =>
      (await _api.postJson('/stream/live/$room/gift', body: {'amount': amount, 'emoji': emoji})).integer('coins');

  Future<StreamConfig> config() async {
    final j = await _api.getJson('/stream/config');
    return StreamConfig(enabled: j.boolean('enabled'), url: j.str('url'));
  }

  /// LiveKit access token (publishing rights only for the room owner).
  Future<({String token, String url})> token(String room) async {
    final j = await _api.getJson('/stream/token', query: {'room': room});
    return (token: j.str('token'), url: j.str('url'));
  }
}
