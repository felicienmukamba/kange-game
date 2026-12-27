import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/countdown_bar.dart';
import '../../domain/content.dart';
import '../../engine/game_run.dart';
import '../common/engine_widgets.dart';
import 'drawing_canvas.dart';
import '../../../../core/services/haptics.dart';

/// Solo "Qui ment ?": three statements, two true and one false — find the lie (8 rounds).
class FindTheLieEngine extends StatefulWidget {
  const FindTheLieEngine({super.key, required this.run});

  final GameRun run;

  @override
  State<FindTheLieEngine> createState() => _FindTheLieEngineState();
}

class _FindTheLieEngineState extends State<FindTheLieEngine> {
  static const _rounds = 8;

  late final List<(List<Statement>, int)> _sets = _build();
  int _index = 0;
  int _score = 0;
  int _right = 0;
  int? _picked;
  Timer? _next;

  List<(List<Statement>, int)> _build() {
    final rnd = widget.run.random();
    final all = [for (final list in widget.run.content.trueFalse.values) ...list];
    final truths = all.where((s) => s.isTrue).toList();
    final lies = all.where((s) => !s.isTrue).toList();
    rnd
      ..shuffle(truths)
      ..shuffle(lies);
    return [
      for (var i = 0; i < _rounds && i < lies.length && i * 2 + 1 < truths.length; i++)
        (() {
          final set = [truths[i * 2], truths[i * 2 + 1], lies[i]];
          rnd.shuffle(set);
          return (set, set.indexWhere((s) => !s.isTrue));
        })(),
    ];
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _pick(int i) {
    if (_picked != null) return;
    final ok = i == _sets[_index].$2;
    setState(() {
      _picked = i;
      if (ok) {
        _right++;
        _score += 15;
      }
    });
    ok ? Haptics.lightImpact() : Haptics.heavyImpact();
    _next = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      if (_index + 1 >= _sets.length) {
        widget.run.onFinish(
          GameOutcome(
            score: _score,
            rating: GameOutcome.ratingOf(_right / _sets.length),
            won: _right >= 6,
            summary: '$_right mensonges démasqués sur ${_sets.length}',
          ),
        );
        return;
      }
      setState(() {
        _index++;
        _picked = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final (statements, lie) = _sets[_index];
    return Column(
      children: [
        GameHud(score: _score, round: _index, total: _sets.length),
        Expanded(
          child: EngineBody(
            child: ListView(
              children: [
                const PromptCard(text: 'Deux vérités, un mensonge.\nLequel est faux ?', fontSize: 18),
                const SizedBox(height: 16),
                for (var i = 0; i < statements.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AnswerButton(
                      label: statements[i].text,
                      leading: '${i + 1}',
                      onTap: () => _pick(i),
                      state: _picked == null ? AnswerState.idle : (i == lie ? AnswerState.wrong : (i == _picked ? AnswerState.selected : AnswerState.correct)),
                    ),
                  ),
                if (_picked != null)
                  Center(
                    child: FeedbackBanner(text: _picked == lie ? 'Démasqué !' : 'Raté, le mensonge était le n°${lie + 1}', positive: _picked == lie),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Solo story dice: write a short story using the three drawn words before the timer ends.
class StoryDiceEngine extends StatefulWidget {
  const StoryDiceEngine({super.key, required this.run});

  final GameRun run;

  @override
  State<StoryDiceEngine> createState() => _StoryDiceEngineState();
}

class _StoryDiceEngineState extends State<StoryDiceEngine> {
  late final List<String> _words;
  late final String _starter;
  final _text = TextEditingController();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    final rnd = widget.run.random();
    final pool = List.of(widget.run.content.storyWords);
    rnd.shuffle(pool);
    _words = pool.take(3).toList();
    _starter = widget.run.game.cfgStr('variant') == 'ideas' ? rnd.pick(widget.run.content.storyIdeas) : rnd.pick(widget.run.content.storyStarters);
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool _uses(String word) => _text.text.toLowerCase().contains(word.split(' ').last.toLowerCase());

  void _finish() {
    if (_done) return;
    _done = true;
    final words = _text.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final used = _words.where(_uses).length;
    widget.run.onFinish(
      GameOutcome(
        score: words + used * 20,
        rating: GameOutcome.ratingOf((words / 60).clamp(0, 1) * 0.5 + used / 6),
        won: used == 3 && words >= 30,
        summary: '$words mots · $used/3 mots imposés',
        details: [_text.text.trim()],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        GameHud(
          score: _words.where(_uses).length * 20,
          timer: CountdownBar(duration: widget.run.timeLimit(120), onElapsed: _finish),
        ),
        Expanded(
          child: EngineBody(
            child: ListView(
              children: [
                PromptCard(text: _starter, fontSize: 16),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [for (final w in _words) Chip(label: Text(w), backgroundColor: _uses(w) ? AppColors.success.withValues(alpha: 0.3) : null)],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _text,
                  maxLines: 8,
                  minLines: 6,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Écris la suite en utilisant les 3 mots…'),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _text.text.trim().isEmpty ? null : _finish, child: const Text('Terminer mon histoire')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Solo drawing: draw the word before time runs out, then rate yourself honestly.
class DrawingSoloEngine extends StatefulWidget {
  const DrawingSoloEngine({super.key, required this.run});

  final GameRun run;

  @override
  State<DrawingSoloEngine> createState() => _DrawingSoloEngineState();
}

class _DrawingSoloEngineState extends State<DrawingSoloEngine> {
  late final String _word = widget.run.random().pick(widget.run.content.drawing);
  final List<Stroke> _strokes = [];
  int _color = drawingPalette.first;
  double _width = 6;
  bool _timeUp = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.run.game.cfgStr('theme');
    final prompt = theme == 'logo' ? 'Crée un logo pour : ${_word.toUpperCase()}' : 'Dessine : ${_word.toUpperCase()}';
    return Column(
      children: [
        GameHud(
          score: _strokes.length,
          timer: _timeUp ? null : CountdownBar(duration: widget.run.timeLimit(60), onElapsed: () => setState(() => _timeUp = true)),
        ),
        Text(_timeUp ? 'Temps écoulé ! Note ton dessin' : prompt, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: DrawingCanvas(strokes: List.of(_strokes), color: _color, width: _width, onStroke: _timeUp ? null : (s) => setState(() => _strokes.add(s))),
          ),
        ),
        if (!_timeUp)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DrawingToolbar(
              color: _color,
              onColor: (c) => setState(() => _color = c),
              width: _width,
              onWidth: (w) => setState(() => _width = w),
              onUndo: _strokes.isEmpty ? null : () => setState(_strokes.removeLast),
              onClear: () => setState(_strokes.clear),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: _timeUp
              ? StarRating(
                  onRated: (stars) => widget.run.onFinish(
                    GameOutcome(score: stars * 20 + _strokes.length, rating: stars * 20, won: stars >= 4, summary: '« $_word » — $stars/5'),
                  ),
                )
              : FilledButton(onPressed: _strokes.isEmpty ? null : () => setState(() => _timeUp = true), child: const Text('J\'ai fini !')),
        ),
      ],
    );
  }
}

/// Five tappable stars.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.onRated, this.label = 'Comment c\'était ?'});

  final ValueChanged<int> onRated;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 40,
                onPressed: () {
                  Haptics.selectionClick();
                  onRated(i);
                },
                icon: const Icon(Icons.star_rounded, color: AppColors.gold),
              ),
          ],
        ),
      ],
    );
  }
}
