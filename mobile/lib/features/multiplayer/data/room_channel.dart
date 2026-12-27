import 'dart:async';

import '../../../core/realtime/realtime_client.dart';
import '../../../core/utils/json.dart';

/// Transport of one multiplayer room, abstracted so the BLoC can be tested offline.
abstract interface class RoomTransport {
  String get roomId;

  /// ROOM / START / ACTION / FINISHED broadcasts and private SYNC / ERROR.
  Stream<Json> get messages;

  Stream<ConnectionStatus> get connection;

  void open({required String gameId, required int maxPlayers});

  /// (Re)joins the room; the server answers with a full SYNC (state + action log).
  void resync();

  void start();

  void action(String type, Json data);

  void finish(Map<String, int> scores);

  void close();
}

/// STOMP protocol of one generic multiplayer room (see backend `RoomService`).
class RoomChannel implements RoomTransport {
  RoomChannel(this._realtime, this.roomId);

  final RealtimeClient _realtime;
  @override
  final String roomId;
  final _messages = StreamController<Json>.broadcast();
  RealtimeSubscription? _topic;
  RealtimeSubscription? _private;
  StreamSubscription<ConnectionStatus>? _status;
  void Function()? _join;

  @override
  Stream<Json> get messages => _messages.stream;

  @override
  Stream<ConnectionStatus> get connection => _realtime.statusChanges;

  @override
  void open({required String gameId, required int maxPlayers}) {
    _topic = _realtime.subscribe('/topic/room/$roomId', _messages.add);
    _private = _realtime.subscribe('/user/queue/room', _messages.add);
    _join = () => _realtime.send('/app/room/$roomId/join', {'gameId': gameId, 'maxPlayers': maxPlayers});
    resync();
    // After a reconnect the server forgot us: join again to get a fresh SYNC.
    _status = _realtime.statusChanges.where((s) => s == ConnectionStatus.connected).skip(_realtime.isConnected ? 0 : 1).listen((_) => resync());
  }

  @override
  void resync() => _join?.call();

  @override
  void start() => _realtime.send('/app/room/$roomId/start');

  @override
  void action(String type, Json data) => _realtime.send('/app/room/$roomId/action', {'type': type, 'data': data});

  @override
  void finish(Map<String, int> scores) => _realtime.send('/app/room/$roomId/finish', {'scores': scores});

  @override
  void close() {
    _realtime.send('/app/room/$roomId/leave');
    _status?.cancel();
    _topic?.cancel();
    _private?.cancel();
    _messages.close();
  }
}
