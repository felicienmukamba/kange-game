import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/realtime/realtime_client.dart';
import '../../core/utils/json.dart';

class ChatMessage extends Equatable {
  const ChatMessage({required this.sender, required this.text, this.at});

  factory ChatMessage.fromJson(Json j) => ChatMessage(sender: j.str('sender'), text: j.str('text'), at: j.date('timestamp'));

  final String sender;
  final String text;
  final DateTime? at;

  bool get system => sender == 'System';

  @override
  List<Object?> get props => [sender, text, at];
}

/// Moderated room chat (`/topic/chat/<room>`). Keeps the last [maxMessages]
/// so a busy live never grows memory or rebuild cost.
class ChatCubit extends Cubit<List<ChatMessage>> {
  ChatCubit({required RealtimeClient realtime, required this.room}) : _realtime = realtime, super(const []) {
    _sub = _realtime.subscribe('/topic/chat/$room', (m) {
      if (isClosed) return;
      final next = [...state, ChatMessage.fromJson(m)];
      emit(next.length > maxMessages ? next.sublist(next.length - maxMessages) : next);
    });
  }

  static const maxMessages = 120;

  final RealtimeClient _realtime;
  final String room;
  late final RealtimeSubscription _sub;

  void send(String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    _realtime.send('/app/chat/$room', {'text': t.length > 500 ? t.substring(0, 500) : t});
  }

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
