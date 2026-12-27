import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

import 'live_repository.dart';

enum LiveVideoStatus { idle, connecting, connected, unavailable, failed }

/// Owns the LiveKit connection of one live and exposes the video to show:
/// the local camera for the host, the host's track for viewers.
///
/// Performance settings: adaptive stream (viewers only receive the resolution
/// they render), dynacast (the host stops encoding unused layers) and simulcast.
class LiveVideo extends ChangeNotifier {
  LiveVideo({required LiveRepository repository, required this.room, required this.host, required this.isHost}) : _repository = repository;

  final LiveRepository _repository;
  final String room;
  final String host;
  final bool isHost;

  Room? _room;
  EventsListener<RoomEvent>? _listener;
  LiveVideoStatus status = LiveVideoStatus.idle;
  VideoTrack? track;
  bool micOn = true;
  bool cameraOn = true;
  String? error;

  Future<void> connect() async {
    status = LiveVideoStatus.connecting;
    notifyListeners();
    try {
      final config = await _repository.config();
      if (!config.enabled) {
        status = LiveVideoStatus.unavailable;
        notifyListeners();
        return;
      }
      final access = await _repository.token(room);
      final lkRoom = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultVideoPublishOptions: VideoPublishOptions(simulcast: true),
          defaultCameraCaptureOptions: CameraCaptureOptions(params: VideoParametersPresets.h720_169),
        ),
      );
      _room = lkRoom;
      _listener = lkRoom.createListener()
        ..on<TrackSubscribedEvent>((_) => _refresh())
        ..on<TrackUnsubscribedEvent>((_) => _refresh())
        ..on<ParticipantDisconnectedEvent>((_) => _refresh())
        ..on<RoomDisconnectedEvent>((_) {
          status = LiveVideoStatus.failed;
          track = null;
          notifyListeners();
        });
      await lkRoom.connect(access.url, access.token);
      if (isHost) {
        await lkRoom.localParticipant?.setCameraEnabled(true);
        await lkRoom.localParticipant?.setMicrophoneEnabled(true);
      }
      status = LiveVideoStatus.connected;
      _refresh();
    } catch (e) {
      status = LiveVideoStatus.failed;
      error = 'Vidéo indisponible : vérifie la caméra et le réseau.';
      notifyListeners();
    }
  }

  void _refresh() {
    final r = _room;
    if (r == null) return;
    track = isHost
        ? r.localParticipant?.videoTrackPublications.firstOrNull?.track
        : r.remoteParticipants[host]?.videoTrackPublications.where((p) => p.subscribed).firstOrNull?.track;
    notifyListeners();
  }

  Future<void> toggleMic() async {
    micOn = !micOn;
    await _room?.localParticipant?.setMicrophoneEnabled(micOn);
    notifyListeners();
  }

  Future<void> toggleCamera() async {
    cameraOn = !cameraOn;
    await _room?.localParticipant?.setCameraEnabled(cameraOn);
    _refresh();
  }

  @override
  void dispose() {
    unawaited(_listener?.dispose());
    final r = _room;
    _room = null;
    if (r != null) unawaited(r.disconnect().then((_) => r.dispose()));
    super.dispose();
  }
}
