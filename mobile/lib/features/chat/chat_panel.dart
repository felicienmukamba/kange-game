import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import 'chat_cubit.dart';

/// Message list + input bound to the nearest [ChatCubit].
class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key, this.overlay = false, this.hint = 'Écris un message…'});

  /// Transparent style for drawing over a video.
  final bool overlay;
  final String hint;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    context.read<ChatCubit>().send(_input.text);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: BlocBuilder<ChatCubit, List<ChatMessage>>(
            builder: (context, messages) => ListView.builder(
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final m = messages[messages.length - 1 - i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Container(
                    padding: widget.overlay ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6) : EdgeInsets.zero,
                    decoration: widget.overlay ? BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12)) : null,
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 14, color: AppColors.text, height: 1.3),
                        children: [
                          TextSpan(
                            text: '${m.sender}  ',
                            style: TextStyle(fontWeight: FontWeight.w800, color: m.system ? AppColors.warning : AppColors.forSeed(m.sender)),
                          ),
                          TextSpan(text: m.text),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: TextField(
            controller: _input,
            maxLength: 500,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _send(),
            decoration: InputDecoration(
              hintText: widget.hint,
              counterText: '',
              isDense: true,
              fillColor: widget.overlay ? Colors.black54 : null,
              suffixIcon: IconButton(icon: const Icon(Icons.send_rounded), onPressed: _send),
            ),
          ),
        ),
      ],
    );
  }
}
