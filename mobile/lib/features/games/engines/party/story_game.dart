import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/utils/seeded_random.dart';
import '../../../multiplayer/domain/lockstep.dart';
import '../../domain/content.dart';
import '../board/board_widgets.dart';
import '../common/engine_widgets.dart';

class StoryState {
  const StoryState({required this.players, required this.starter, required this.maxLines, this.lines = const [], this.turn = 0, this.left = const {}});

  final List<String> players;
  final String starter;
  final int maxLines;
  final List<(String, String)> lines;
  final int turn;
  final Set<String> left;

  bool get finished => lines.length >= maxLines;

  String get current => players[turn];
}

/// Collective story: each player adds one sentence in turn (story, brainstorm, chain challenge…).
class StoryGame extends LockstepGame<StoryState> {
  const StoryGame(super.game, this.content);

  final GameContent content;

  @override
  int get maxPlayers => 12;

  @override
  StoryState initial(List<String> players, int seed) {
    final rnd = SeededRandom(seed);
    final starter = switch (game.cfgStr('variant')) {
      'ideas' => 'Sujet : ${rnd.pick(content.storyIdeas)}. Chacun ajoute une idée !',
      _ => rnd.pick(content.storyStarters),
    };
    return StoryState(players: players, starter: starter, maxLines: (players.length * 3).clamp(6, 24));
  }

  int _next(StoryState s) {
    var t = s.turn;
    for (var i = 0; i < s.players.length; i++) {
      t = (t + 1) % s.players.length;
      if (!s.left.contains(s.players[t])) return t;
    }
    return t;
  }

  @override
  StoryState apply(StoryState s, RoomAction a) {
    if (s.finished) return s;
    if (a.type == RoomAction.left) {
      final next = StoryState(players: s.players, starter: s.starter, maxLines: s.maxLines, lines: s.lines, turn: s.turn, left: {...s.left, a.sender});
      return s.current == a.sender
          ? StoryState(players: s.players, starter: s.starter, maxLines: s.maxLines, lines: s.lines, turn: _next(next), left: next.left)
          : next;
    }
    if (a.type != 'line' || a.sender != s.current) return s;
    var text = a.data.str('t').trim();
    if (text.isEmpty) return s;
    if (text.length > 160) text = text.substring(0, 160);
    return StoryState(players: s.players, starter: s.starter, maxLines: s.maxLines, lines: [...s.lines, (a.sender, text)], turn: _next(s), left: s.left);
  }

  @override
  bool isFinished(StoryState s) => s.finished;

  @override
  Map<String, int> scores(StoryState s) => {for (final p in s.players) p: s.lines.where((l) => l.$1 == p).fold<int>(0, (a, l) => a + 10 + l.$2.length ~/ 20)};

  @override
  String? turnOf(StoryState s) => s.finished ? null : s.current;

  @override
  Widget buildView(BuildContext context, LockstepView<StoryState> view) => _StoryView(view: view);
}

class _StoryView extends StatefulWidget {
  const _StoryView({required this.view});

  final LockstepView<StoryState> view;

  @override
  State<_StoryView> createState() => _StoryViewState();
}

class _StoryViewState extends State<_StoryView> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send() {
    if (_input.text.trim().isEmpty) return;
    widget.view.send('line', {'t': _input.text});
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final s = view.state;
    final myTurn = !s.finished && s.current == view.me && !view.spectator;
    return Column(
      children: [
        if (s.finished)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Histoire terminée !', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          )
        else
          TurnBanner(players: s.players, current: s.current, me: view.me, passAndPlay: view.passAndPlay),
        Expanded(
          child: EngineBody(
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                for (final (author, text) in s.lines.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: AppColors.forSeed(author).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(fontSize: 16, height: 1.4, color: AppColors.text),
                          children: [
                            TextSpan(
                              text: '$author  ',
                              style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.forSeed(author)),
                            ),
                            TextSpan(text: text),
                          ],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PromptCard(text: s.starter, fontSize: 17),
                ),
              ],
            ),
          ),
        ),
        if (myTurn)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _input,
                autofocus: true,
                maxLength: 160,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: view.passAndPlay ? '${view.me}, continue l\'histoire…' : 'Continue l\'histoire…',
                  counterText: '',
                  suffixIcon: IconButton(icon: const Icon(Icons.send_rounded), onPressed: _send),
                ),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('${s.lines.length} / ${s.maxLines} phrases', style: const TextStyle(color: AppColors.textMuted)),
          ),
      ],
    );
  }
}
