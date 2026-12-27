import 'package:flutter/material.dart';

import '../../catalog/domain/catalog.dart';
import '../../multiplayer/domain/lockstep.dart';
import '../domain/content.dart';
import '../engines/arcade/arcade_host.dart';
import '../engines/arcade/dodge_game.dart';
import '../engines/arcade/flappy_game.dart';
import '../engines/arcade/motion_games.dart';
import '../engines/arcade/runner_game.dart';
import '../engines/arcade/snake_game.dart';
import '../engines/arcade/stack_game.dart';
import '../engines/board/cards_game.dart';
import '../engines/board/checkers.dart';
import '../engines/board/chess_game.dart';
import '../engines/board/connect_four.dart';
import '../engines/board/ludo.dart';
import '../engines/board/rps_game.dart';
import '../engines/board/tic_tac_toe.dart';
import '../engines/chance/risk_engine.dart';
import '../engines/chance/spin_wheel_engine.dart';
import '../engines/knowledge/guess_engine.dart';
import '../engines/knowledge/pixel_reveal_engine.dart';
import '../engines/knowledge/quiz_engine.dart';
import '../engines/knowledge/true_false_engine.dart';
import '../engines/logic/memory_engine.dart';
import '../engines/logic/odd_one_out_engine.dart';
import '../engines/logic/quick_question_engine.dart';
import '../engines/logic/sliding_engine.dart';
import '../engines/logic/stroop_engine.dart';
import '../engines/logic/sudoku_engine.dart';
import '../engines/party/bluff_game.dart';
import '../engines/party/drawing_game.dart';
import '../engines/party/party_solo_engines.dart';
import '../engines/party/performance_engine.dart';
import '../engines/party/poll_game.dart';
import '../engines/party/story_game.dart';
import '../engines/party/truth_dare_game.dart';
import '../engines/reflex/aim_engine.dart';
import '../engines/reflex/reaction_engine.dart';
import '../engines/reflex/tap_battle_engine.dart';
import '../engines/reflex/timing_engine.dart';
import '../engines/words/anagram_engine.dart';
import '../engines/words/categories_engine.dart';
import '../engines/words/hangman_engine.dart';
import '../engines/words/typing_engine.dart';
import 'game_run.dart';
import 'race_game.dart';

enum PlayMode {
  solo('Solo', Icons.person_rounded),
  local('Entre amis, un seul téléphone', Icons.groups_rounded),
  online('En ligne', Icons.public_rounded),
  live('En live', Icons.sensors_rounded);

  const PlayMode(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// How a game is played online.
enum OnlineKind {
  none,

  /// Server-run quiz room (questions, timer and scoring on the server).
  quizRoom,

  /// Same seeded solo run for everyone, scores compared.
  race,

  /// Deterministic rules replayed from the server's action log.
  lockstep,
}

typedef SoloBuilder = Widget Function(GameRun run);
typedef LockstepFactory = LockstepGame<dynamic> Function(GameDefinition game, GameContent content);

class EngineSpec {
  const EngineSpec({
    required this.id,
    required this.name,
    this.solo,
    this.lockstep,
    this.online = OnlineKind.race,
    this.local = false,
    this.live = false,
    this.soloVsBots = false,
  });

  final String id;
  final String name;

  /// Solo widget (null when solo uses [lockstep] against bots / alone).
  final SoloBuilder? solo;
  final LockstepFactory? lockstep;
  final OnlineKind online;

  /// Pass & play on one device.
  final bool local;

  /// Can be hosted by a streamer during a live.
  final bool live;

  /// Solo means [lockstep] against bots (or alone for 1-player rules).
  final bool soloVsBots;

  bool get isFeature => id == 'feature';

  Set<PlayMode> get modes => {
    if (solo != null || soloVsBots) PlayMode.solo,
    if (local) PlayMode.local,
    if (online != OnlineKind.none) PlayMode.online,
    if (live) PlayMode.live,
  };
}

Widget _arcade(GameRun run, ArcadeGame Function() create) => ArcadeHost(run: run, create: create);

/// Every engine the catalogue can reference.
abstract final class EngineRegistry {
  static final Map<String, EngineSpec> specs = {for (final s in _all) s.id: s};

  static EngineSpec of(String id) => specs[id] ?? specs['feature']!;

  static Set<PlayMode> modesFor(GameDefinition game) => of(game.engine).modes;

  /// The lockstep rules used online / locally for [game], wrapping solo engines in a race.
  static LockstepGame<dynamic>? onlineGame(GameDefinition game, GameContent content) {
    final spec = of(game.engine);
    return switch (spec.online) {
      OnlineKind.lockstep => spec.lockstep!(game, content),
      OnlineKind.race => RaceGame(game, content: content, solo: spec.solo!),
      _ => null,
    };
  }

  static final List<EngineSpec> _all = [
    // ---------------------------------------------------------- knowledge
    EngineSpec(
      id: 'quiz',
      name: 'Quiz',
      solo: (r) => QuizEngine(run: r),
      online: OnlineKind.quizRoom,
      live: true,
    ),
    EngineSpec(
      id: 'true_false',
      name: 'Vrai ou faux',
      solo: (r) => TrueFalseEngine(run: r),
    ),
    EngineSpec(
      id: 'guess',
      name: 'Devinettes',
      solo: (r) => GuessEngine(run: r),
    ),
    EngineSpec(
      id: 'pixel_reveal',
      name: 'Image mystère',
      solo: (r) => PixelRevealEngine(run: r),
    ),
    // ---------------------------------------------------------- words
    EngineSpec(
      id: 'hangman',
      name: 'Pendu',
      solo: (r) => HangmanEngine(run: r),
    ),
    EngineSpec(
      id: 'anagram',
      name: 'Anagrammes',
      solo: (r) => AnagramEngine(run: r),
    ),
    EngineSpec(
      id: 'categories',
      name: 'Petit bac',
      solo: (r) => CategoriesEngine(run: r),
    ),
    EngineSpec(
      id: 'typing',
      name: 'Frappe rapide',
      solo: (r) => TypingEngine(run: r),
    ),
    // ---------------------------------------------------------- logic & memory
    EngineSpec(
      id: 'math',
      name: 'Calcul mental',
      solo: (r) => QuickQuestionEngine.math(run: r),
    ),
    EngineSpec(
      id: 'sequence',
      name: 'Suites logiques',
      solo: (r) => QuickQuestionEngine.sequence(run: r),
    ),
    EngineSpec(
      id: 'memory',
      name: 'Mémoire',
      solo: (r) => MemoryEngine(run: r),
    ),
    EngineSpec(
      id: 'sudoku',
      name: 'Sudoku',
      solo: (r) => SudokuEngine(run: r),
    ),
    EngineSpec(
      id: 'sliding',
      name: 'Taquin',
      solo: (r) => SlidingEngine(run: r),
    ),
    EngineSpec(
      id: 'odd_one_out',
      name: 'Trouve l\'intrus',
      solo: (r) => OddOneOutEngine(run: r),
    ),
    EngineSpec(
      id: 'stroop',
      name: 'Perception',
      solo: (r) => StroopEngine(run: r),
    ),
    // ---------------------------------------------------------- reflexes
    EngineSpec(
      id: 'reaction',
      name: 'Réflexes',
      solo: (r) => ReactionEngine(run: r),
    ),
    EngineSpec(
      id: 'tap_battle',
      name: 'Tap battle',
      solo: (r) => TapBattleEngine(run: r),
    ),
    EngineSpec(
      id: 'aim',
      name: 'Précision',
      solo: (r) => AimEngine(run: r),
    ),
    EngineSpec(
      id: 'timing',
      name: 'Timing parfait',
      solo: (r) => TimingEngine(run: r),
    ),
    // ---------------------------------------------------------- arcade
    EngineSpec(id: 'stack', name: 'Tour infinie', solo: (r) => _arcade(r, StackGame.new)),
    EngineSpec(id: 'snake', name: 'Snake', solo: (r) => _arcade(r, () => SnakeGame(r.random()))),
    EngineSpec(id: 'flappy', name: 'Flappy', solo: (r) => _arcade(r, () => FlappyGame(r.random()))),
    EngineSpec(id: 'runner', name: 'Runner', solo: (r) => _arcade(r, () => RunnerGame(r.random()))),
    EngineSpec(
      id: 'dodge',
      name: 'Esquive',
      solo: (r) => _arcade(
        r,
        () => DodgeGame(
          r.random(),
          variant: r.game.cfgStr('variant'),
          surviveSeconds: r.game.config['time'] is int ? r.game.cfgInt('time', 60) : null,
          hardcore: r.game.cfgBool('hardcore'),
        ),
      ),
    ),
    EngineSpec(id: 'tilt', name: 'Inclinaison', solo: (r) => _arcade(r, () => TiltGame(r.random()))),
    EngineSpec(id: 'shake', name: 'Secousses', solo: (r) => _arcade(r, ShakeGame.new)),
    // ---------------------------------------------------------- chance
    EngineSpec(
      id: 'spin_wheel',
      name: 'Roue & hasard',
      solo: (r) => SpinWheelEngine(run: r),
    ),
    EngineSpec(
      id: 'risk',
      name: 'Risque & gain',
      solo: (r) => RiskEngine(run: r),
    ),
    // ---------------------------------------------------------- board & cards (rules + bots)
    EngineSpec(id: 'tic_tac_toe', name: 'Morpion', lockstep: (g, _) => TicTacToeGame(g), online: OnlineKind.lockstep, local: true, soloVsBots: true),
    EngineSpec(id: 'connect_four', name: 'Puissance 4', lockstep: (g, _) => ConnectFourGame(g), online: OnlineKind.lockstep, local: true, soloVsBots: true),
    EngineSpec(id: 'checkers', name: 'Dames', lockstep: (g, _) => CheckersGame(g), online: OnlineKind.lockstep, local: true, soloVsBots: true),
    EngineSpec(id: 'chess', name: 'Échecs', lockstep: (g, _) => ChessGame(g), online: OnlineKind.lockstep, local: true, soloVsBots: true),
    EngineSpec(id: 'ludo', name: 'Ludo', lockstep: (g, _) => LudoGame(g), online: OnlineKind.lockstep, local: true, soloVsBots: true),
    EngineSpec(id: 'cards', name: 'Couleurs (cartes)', lockstep: (g, _) => CardsGame(g), online: OnlineKind.lockstep, local: true, soloVsBots: true),
    EngineSpec(id: 'rps', name: 'Pierre-feuille-ciseaux', lockstep: (g, _) => RpsGame(g), online: OnlineKind.lockstep, local: true, soloVsBots: true),
    // ---------------------------------------------------------- party
    const EngineSpec(id: 'poll', name: 'Sondages & débats', lockstep: PollGame.new, online: OnlineKind.lockstep, local: true, live: true, soloVsBots: true),
    const EngineSpec(id: 'truth_dare', name: 'Action ou vérité', lockstep: TruthDareGame.new, online: OnlineKind.lockstep, local: true, soloVsBots: true),
    EngineSpec(
      id: 'bluff',
      name: 'Bluff',
      solo: (r) => FindTheLieEngine(run: r),
      lockstep: (g, _) => BluffGame(g),
      online: OnlineKind.lockstep,
      local: true,
    ),
    EngineSpec(
      id: 'story',
      name: 'Histoire collective',
      solo: (r) => StoryDiceEngine(run: r),
      lockstep: StoryGame.new,
      online: OnlineKind.lockstep,
      local: true,
    ),
    EngineSpec(
      id: 'drawing',
      name: 'Dessin',
      solo: (r) => DrawingSoloEngine(run: r),
      lockstep: DrawingGame.new,
      online: OnlineKind.lockstep,
      local: true,
    ),
    EngineSpec(
      id: 'performance',
      name: 'Défi caméra / live',
      solo: (r) => PerformanceEngine(run: r),
      online: OnlineKind.none,
      live: true,
    ),
    // ---------------------------------------------------------- platform features
    const EngineSpec(id: 'feature', name: 'Fonctionnalité', online: OnlineKind.none),
  ];
}
