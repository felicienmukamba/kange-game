import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/json.dart';
import '../../../../core/utils/seeded_random.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/countdown_bar.dart';
import '../../../multiplayer/domain/lockstep.dart';
import '../../domain/content.dart';
import '../board/board_widgets.dart';
import 'drawing_canvas.dart';
import '../../../../core/services/haptics.dart';

class DrawingState {
  const DrawingState({
    required this.players,
    required this.seed,
    this.round = 0,
    this.word = '',
    this.strokes = const [],
    this.chat = const [],
    this.found = const [],
    this.scores = const {},
    this.roundStart = 0,
    this.left = const {},
  });

  final List<String> players;
  final int seed;

  /// Round index; the drawer is `players[round]`.
  final int round;
  final String word;
  final List<Stroke> strokes;

  /// (player, message) — correct guesses are replaced by a "found" notice.
  final List<(String, String)> chat;

  /// Players who found the word this round, in order.
  final List<String> found;
  final Map<String, int> scores;

  /// Server time of the round start (for the countdown).
  final int roundStart;
  final Set<String> left;

  bool get finished => round >= players.length;

  String get drawer => players[round];

  List<String> get guessers => [
    for (final p in players)
      if (p != drawer && !left.contains(p)) p,
  ];

  DrawingState copyWith({
    int? round,
    String? word,
    List<Stroke>? strokes,
    List<(String, String)>? chat,
    List<String>? found,
    Map<String, int>? scores,
    int? roundStart,
    Set<String>? left,
  }) => DrawingState(
    players: players,
    seed: seed,
    round: round ?? this.round,
    word: word ?? this.word,
    strokes: strokes ?? this.strokes,
    chat: chat ?? this.chat,
    found: found ?? this.found,
    scores: scores ?? this.scores,
    roundStart: roundStart ?? this.roundStart,
    left: left ?? this.left,
  );
}

/// Draw & guess: each player draws a secret word once while the others type guesses.
/// Finders score 15/10/5 by order, the drawer 5 per finder. In pass & play the
/// drawer taps who found it (guesses are said out loud).
class DrawingGame extends LockstepGame<DrawingState> {
  const DrawingGame(super.game, this.content);

  final GameContent content;

  static const roundSeconds = 75;

  @override
  int get maxPlayers => 12;

  String _wordFor(int seed, int round) => SeededRandom(seed ^ ((round + 1) * 7368787)).pick(content.drawing);

  @override
  DrawingState initial(List<String> players, int seed) =>
      DrawingState(players: players, seed: seed, word: _wordFor(seed, 0), scores: {for (final p in players) p: 0});

  DrawingState _nextRound(DrawingState s, int time) {
    var round = s.round + 1;
    while (round < s.players.length && s.left.contains(s.players[round])) {
      round++;
    }
    return s.copyWith(
      round: round,
      word: round < s.players.length ? _wordFor(s.seed, round) : '',
      strokes: const [],
      found: const [],
      chat: [...s.chat, ('', '— Le mot était « ${s.word} » —')],
      roundStart: time,
    );
  }

  DrawingState _credit(DrawingState s, String finder, int time) {
    if (s.found.contains(finder) || finder == s.drawer) return s;
    final points = switch (s.found.length) {
      0 => 15,
      1 => 10,
      _ => 5,
    };
    final scores = Map.of(s.scores)
      ..[finder] = (s.scores[finder] ?? 0) + points
      ..[s.drawer] = (s.scores[s.drawer] ?? 0) + 5;
    final next = s.copyWith(found: [...s.found, finder], scores: scores, chat: [...s.chat, ('', '$finder a trouvé !')]);
    return next.guessers.every(next.found.contains) ? _nextRound(next, time) : next;
  }

  @override
  DrawingState apply(DrawingState s, RoomAction a) {
    if (s.finished) return s;
    final start = s.roundStart == 0 ? s.copyWith(roundStart: a.serverTime) : s;
    if (a.type == RoomAction.left) {
      final next = start.copyWith(left: {...start.left, a.sender});
      if (next.drawer == a.sender) return _nextRound(next, a.serverTime);
      return next.guessers.isNotEmpty && next.guessers.every(next.found.contains) ? _nextRound(next, a.serverTime) : next;
    }
    final isDrawer = a.sender == start.drawer;
    switch (a.type) {
      case 'stroke' when isDrawer:
        final pts = Stroke.parsePoints(a.data.list('p'));
        if (pts.isEmpty || start.strokes.length > 2000) return start;
        final width = a.data.dbl('w', 4).clamp(1, 20).toDouble();
        return start.copyWith(strokes: [...start.strokes, Stroke(pts, a.data.integer('c', 0xFFFFFFFF), width)]);
      case 'undo' when isDrawer && start.strokes.isNotEmpty:
        return start.copyWith(strokes: start.strokes.sublist(0, start.strokes.length - 1));
      case 'clear' when isDrawer:
        return start.copyWith(strokes: const []);
      case 'found' when isDrawer:
        return _credit(start, a.data.str('p'), a.serverTime);
      case 'end' when isDrawer || a.sender == start.players.first:
        return _nextRound(start, a.serverTime);
      case 'guess' when !isDrawer && !start.found.contains(a.sender):
        final text = a.data.str('t').trim();
        if (text.isEmpty) return start;
        if (answerMatches(text, [start.word])) return _credit(start, a.sender, a.serverTime);
        final chat = [...start.chat, (a.sender, text.length > 60 ? text.substring(0, 60) : text)];
        return start.copyWith(chat: chat.length > 60 ? chat.sublist(chat.length - 60) : chat);
    }
    return start;
  }

  @override
  bool isFinished(DrawingState s) => s.finished;

  @override
  Map<String, int> scores(DrawingState s) => s.scores;

  @override
  String? turnOf(DrawingState s) => s.finished ? null : s.drawer;

  @override
  Widget buildView(BuildContext context, LockstepView<DrawingState> view) => _DrawingView(view: view);
}

class _DrawingView extends StatefulWidget {
  const _DrawingView({required this.view});

  final LockstepView<DrawingState> view;

  @override
  State<_DrawingView> createState() => _DrawingViewState();
}

class _DrawingViewState extends State<_DrawingView> {
  int _color = drawingPalette.first;
  double _width = 6;
  bool _wordShown = false;
  final _guess = TextEditingController();

  @override
  void didUpdateWidget(_DrawingView old) {
    super.didUpdateWidget(old);
    if (old.view.state.round != widget.view.state.round) _wordShown = false;
  }

  @override
  void dispose() {
    _guess.dispose();
    super.dispose();
  }

  void _sendGuess() {
    if (_guess.text.trim().isEmpty) return;
    widget.view.send('guess', {'t': _guess.text});
    _guess.clear();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final s = view.state;
    if (s.finished) {
      final ranked = ranking(s.scores);
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Center(child: Icon(Icons.brush_rounded, size: 56, color: AppColors.rose)),
          for (final e in ranked)
            ListTile(
              title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: Text('${e.value} pts'),
            ),
        ],
      );
    }
    final amDrawer = s.drawer == view.me && !view.spectator;
    // Pass & play: the word is hidden until the drawer asks for it.
    final showWord = amDrawer && (!view.passAndPlay || _wordShown);

    return Column(
      children: [
        ScoreStrip(players: s.players, scores: s.scores, highlight: s.drawer),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: showWord
                    ? Text(
                        'Dessine : ${s.word.toUpperCase()}',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: AppColors.gold),
                      )
                    : amDrawer
                    ? TextButton(onPressed: () => setState(() => _wordShown = true), child: Text('${s.drawer} : voir le mot secret'))
                    : Text('${s.drawer} dessine · ${s.word.length} lettres', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              if (amDrawer) TextButton(onPressed: () => view.send('end'), child: const Text('Passer')),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: CountdownBar(
            key: ValueKey(s.round),
            duration: const Duration(seconds: DrawingGame.roundSeconds),
            onElapsed: amDrawer ? () => view.send('end') : null,
            height: 6,
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: DrawingCanvas(
              strokes: s.strokes,
              color: _color,
              width: _width,
              onStroke: showWord ? (stroke) => view.send('stroke', {'p': stroke.flatPoints(), 'c': stroke.color, 'w': stroke.width}) : null,
            ),
          ),
        ),
        if (showWord)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DrawingToolbar(
              color: _color,
              onColor: (c) => setState(() => _color = c),
              width: _width,
              onWidth: (w) => setState(() => _width = w),
              onUndo: () => view.send('undo'),
              onClear: () => view.send('clear'),
            ),
          ),
        if (amDrawer && view.passAndPlay && showWord)
          Wrap(
            spacing: 8,
            children: [
              for (final p in s.guessers)
                ActionChip(
                  label: Text(s.found.contains(p) ? p : 'Trouvé par $p'),
                  onPressed: s.found.contains(p)
                      ? null
                      : () {
                          Haptics.mediumImpact();
                          view.send('found', {'p': p});
                        },
                ),
            ],
          ),
        if (!amDrawer && !view.passAndPlay) ...[
          SizedBox(
            height: 72,
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final (who, msg) in s.chat.reversed.take(20))
                  Text(
                    who.isEmpty ? msg : '$who : $msg',
                    style: TextStyle(color: who.isEmpty ? AppColors.success : AppColors.textMuted, fontWeight: who.isEmpty ? FontWeight.w800 : FontWeight.w500),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: s.found.contains(view.me)
                  ? const Text('Trouvé ! Attends les autres…', style: TextStyle(fontWeight: FontWeight.w800))
                  : TextField(
                      controller: _guess,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendGuess(),
                      decoration: InputDecoration(
                        hintText: 'Ta proposition…',
                        suffixIcon: IconButton(icon: const Icon(Icons.send_rounded), onPressed: _sendGuess),
                      ),
                    ),
            ),
          ),
        ],
      ],
    );
  }
}
