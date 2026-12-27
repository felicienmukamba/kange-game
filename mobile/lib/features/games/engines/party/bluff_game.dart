import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/json.dart';
import '../../../multiplayer/domain/lockstep.dart';
import '../board/board_widgets.dart';
import '../common/engine_widgets.dart';

class BluffEntry {
  const BluffEntry(this.statements, this.lie);

  final List<String> statements;
  final int lie;
}

class BluffState {
  const BluffState({
    required this.players,
    this.entries = const {},
    this.target = 0,
    this.guesses = const {},
    this.revealed = false,
    this.scores = const {},
    this.left = const {},
  });

  final List<String> players;
  final Map<String, BluffEntry> entries;

  /// Index into [order] of the player whose statements are being guessed.
  final int target;
  final Map<String, int> guesses;
  final bool revealed;
  final Map<String, int> scores;
  final Set<String> left;

  List<String> get active => [
    for (final p in players)
      if (!left.contains(p)) p,
  ];

  /// Players with statements, in seat order.
  List<String> get order => [
    for (final p in players)
      if (entries.containsKey(p)) p,
  ];

  bool get writing => active.any((p) => !entries.containsKey(p));

  bool get finished => !writing && target >= order.length;

  String? get targetPlayer => !writing && target < order.length ? order[target] : null;

  List<String> get guessers => [
    for (final p in active)
      if (p != targetPlayer) p,
  ];

  BluffState copyWith({
    Map<String, BluffEntry>? entries,
    int? target,
    Map<String, int>? guesses,
    bool? revealed,
    Map<String, int>? scores,
    Set<String>? left,
  }) => BluffState(
    players: players,
    entries: entries ?? this.entries,
    target: target ?? this.target,
    guesses: guesses ?? this.guesses,
    revealed: revealed ?? this.revealed,
    scores: scores ?? this.scores,
    left: left ?? this.left,
  );
}

/// "Deux vérités, un mensonge" (also "Qui ment ?", "Jeu du traître", "Qui me connaît le mieux ?").
/// Everyone writes two truths and a lie, then guesses the others' lies.
/// +10 for spotting a lie, +5 to the author for each player fooled.
class BluffGame extends LockstepGame<BluffState> {
  const BluffGame(super.game);

  @override
  int get maxPlayers => 10;

  @override
  BluffState initial(List<String> players, int seed) => BluffState(players: players, scores: {for (final p in players) p: 0});

  BluffState _reveal(BluffState s) {
    final target = s.targetPlayer!;
    final lie = s.entries[target]!.lie;
    final scores = Map.of(s.scores);
    for (final e in s.guesses.entries) {
      if (e.value == lie) {
        scores[e.key] = (scores[e.key] ?? 0) + 10;
      } else {
        scores[target] = (scores[target] ?? 0) + 5;
      }
    }
    return s.copyWith(revealed: true, scores: scores);
  }

  BluffState _checkAllGuessed(BluffState s) => !s.writing && !s.revealed && s.targetPlayer != null && s.guessers.every(s.guesses.containsKey) ? _reveal(s) : s;

  @override
  BluffState apply(BluffState s, RoomAction a) {
    if (s.finished) return s;
    if (a.type == RoomAction.left) {
      final entries = Map.of(s.entries)..remove(a.sender);
      var next = s.copyWith(left: {...s.left, a.sender}, entries: s.writing ? entries : null);
      if (!next.writing && next.targetPlayer == a.sender) next = next.copyWith(target: next.target + 1, guesses: const {}, revealed: false);
      return _checkAllGuessed(next);
    }
    if (!s.active.contains(a.sender)) return s;
    switch (a.type) {
      case 'write' when s.writing && !s.entries.containsKey(a.sender):
        final statements = a.data.strList('s').map((t) => t.trim()).where((t) => t.isNotEmpty).map((t) => t.length > 120 ? t.substring(0, 120) : t).toList();
        final lie = a.data.integer('lie', -1);
        if (statements.length != 3 || lie < 0 || lie > 2) return s;
        return _checkAllGuessed(s.copyWith(entries: {...s.entries, a.sender: BluffEntry(statements, lie)}));
      case 'guess' when !s.writing && !s.revealed && a.sender != s.targetPlayer && !s.guesses.containsKey(a.sender):
        final i = a.data.integer('i', -1);
        if (i < 0 || i > 2) return s;
        return _checkAllGuessed(s.copyWith(guesses: {...s.guesses, a.sender: i}));
      case 'next' when s.revealed && (a.sender == s.targetPlayer || a.sender == s.active.first):
        return s.copyWith(target: s.target + 1, guesses: const {}, revealed: false);
    }
    return s;
  }

  @override
  bool isFinished(BluffState s) => s.finished;

  @override
  Map<String, int> scores(BluffState s) => s.scores;

  @override
  String? actorOf(BluffState s) {
    if (s.finished) return null;
    if (s.writing) return s.active.firstWhere((p) => !s.entries.containsKey(p));
    if (!s.revealed) return s.guessers.firstWhere((p) => !s.guesses.containsKey(p), orElse: () => s.targetPlayer!);
    return s.targetPlayer;
  }

  @override
  Widget buildView(BuildContext context, LockstepView<BluffState> view) => _BluffView(view: view);
}

class _BluffView extends StatelessWidget {
  const _BluffView({required this.view});

  final LockstepView<BluffState> view;

  @override
  Widget build(BuildContext context) {
    final s = view.state;
    if (s.finished) {
      final ranked = ranking(s.scores);
      return EngineBody(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            const Center(child: Icon(Icons.psychology_alt_rounded, size: 56, color: AppColors.lilac)),
            for (final e in ranked)
              ListTile(
                title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w800)),
                trailing: Text('${e.value} pts'),
              ),
          ],
        ),
      );
    }
    return Column(
      children: [
        ScoreStrip(players: s.active, scores: s.scores, highlight: s.targetPlayer),
        Expanded(
          child: EngineBody(
            child: s.writing ? _Writer(view: view) : _Guess(view: view),
          ),
        ),
      ],
    );
  }
}

class _Writer extends StatefulWidget {
  const _Writer({required this.view});

  final LockstepView<BluffState> view;

  @override
  State<_Writer> createState() => _WriterState();
}

class _WriterState extends State<_Writer> {
  final _controllers = List.generate(3, (_) => TextEditingController());
  int _lie = 2;

  @override
  void didUpdateWidget(_Writer old) {
    super.didUpdateWidget(old);
    // Pass & play: a new person holds the phone, clear the form.
    if (old.view.me != widget.view.me) {
      for (final c in _controllers) {
        c.clear();
      }
      _lie = 2;
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.view.state;
    final done = s.entries.containsKey(widget.view.me);
    if (done || widget.view.spectator) {
      return Center(
        child: Text('⏳ En attente des autres joueurs (${s.entries.length}/${s.active.length})', style: const TextStyle(color: AppColors.textMuted)),
      );
    }
    final ready = _controllers.every((c) => c.text.trim().isNotEmpty);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Text('${widget.view.passAndPlay ? '${widget.view.me}, ' : ''}écris 2 vérités et 1 mensonge sur toi', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text('Coche celle qui est fausse. Les autres devront la trouver !', style: TextStyle(color: AppColors.textMuted)),
        const SizedBox(height: 16),
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Le mensonge',
                  onPressed: () => setState(() => _lie = i),
                  icon: Icon(_lie == i ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: _lie == i ? AppColors.ember : null),
                ),
                Expanded(
                  child: TextField(
                    controller: _controllers[i],
                    maxLength: 120,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: _lie == i ? 'Mensonge' : 'Vérité ${i < _lie ? i + 1 : i}', counterText: ''),
                  ),
                ),
              ],
            ),
          ),
        FilledButton(
          onPressed: ready
              ? () => widget.view.send('write', {
                  's': [for (final c in _controllers) c.text],
                  'lie': _lie,
                })
              : null,
          child: const Text('Valider'),
        ),
      ],
    );
  }
}

class _Guess extends StatelessWidget {
  const _Guess({required this.view});

  final LockstepView<BluffState> view;

  @override
  Widget build(BuildContext context) {
    final s = view.state;
    final target = s.targetPlayer!;
    final entry = s.entries[target]!;
    final myGuess = s.guesses[view.me];
    final isTarget = view.me == target;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Text(
          isTarget && !view.passAndPlay ? 'Les autres cherchent ton mensonge…' : 'Quel est le mensonge de $target ?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnswerButton(
              label: entry.statements[i],
              leading: '${i + 1}',
              state: s.revealed
                  ? (i == entry.lie ? AnswerState.wrong : AnswerState.correct)
                  : (myGuess == null
                        ? (isTarget || view.spectator ? AnswerState.disabled : AnswerState.idle)
                        : (myGuess == i ? AnswerState.selected : AnswerState.disabled)),
              onTap: () => view.send('guess', {'i': i}),
            ),
          ),
        if (!s.revealed) Text('Réponses : ${s.guesses.length} / ${s.guessers.length}', style: const TextStyle(color: AppColors.textMuted)),
        if (s.revealed) ...[
          Text('Le mensonge était le n°${entry.lie + 1}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 4),
          Text(
            'Trouvé par : ${[for (final e in s.guesses.entries)
              if (e.value == entry.lie) e.key].join(', ').ifEmpty('personne')}',
            style: const TextStyle(color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          if (!view.spectator && (isTarget || view.me == s.active.first)) FilledButton(onPressed: () => view.send('next'), child: const Text('Suivant')),
        ],
      ],
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
