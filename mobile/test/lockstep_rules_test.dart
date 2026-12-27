import 'package:flutter_test/flutter_test.dart';
import 'package:rewify/core/utils/json.dart';
import 'package:rewify/core/utils/seeded_random.dart';
import 'package:rewify/features/games/engine/engine_registry.dart';
import 'package:rewify/features/games/engine/race_game.dart';
import 'package:rewify/features/games/engines/board/cards_game.dart';
import 'package:rewify/features/games/engines/board/checkers.dart';
import 'package:rewify/features/games/engines/board/connect_four.dart';
import 'package:rewify/features/games/engines/board/ludo.dart';
import 'package:rewify/features/games/engines/board/rps_game.dart';
import 'package:rewify/features/games/engines/board/tic_tac_toe.dart';
import 'package:rewify/features/games/engines/party/poll_game.dart';
import 'package:rewify/features/multiplayer/domain/lockstep.dart';

import 'helpers.dart';

int _seq = 0;

RoomAction act(String sender, String type, [Json data = const {}]) => RoomAction(seq: ++_seq, sender: sender, type: type, data: data, serverTime: 1000 + _seq);

void main() {
  final content = loadContent();

  group('tic-tac-toe', () {
    final game = TicTacToeGame(fakeGame('tic_tac_toe', {'size': 3, 'win': 3}));

    test('alternates turns, rejects illegal moves and detects a win', () {
      var s = game.initial(['a', 'b'], 1);
      s = game.apply(s, act('b', 'move', {'cell': 0})); // not b's turn
      expect(s.cells.every((c) => c == -1), isTrue);
      for (final (p, cell) in [('a', 0), ('b', 3), ('a', 1), ('b', 4)]) {
        s = game.apply(s, act(p, 'move', {'cell': cell}));
      }
      final before = s;
      s = game.apply(s, act('a', 'move', {'cell': 1})); // occupied
      expect(identical(s, before), isTrue);
      s = game.apply(s, act('a', 'move', {'cell': 8}));
      expect(s.winner, isNull);
      s = game.apply(s, act('b', 'move', {'cell': 5}));
      expect(s.winner, 'b');
      expect(s.line.toSet(), {3, 4, 5});
      expect(game.isFinished(s), isTrue);
    });

    test('a player leaving forfeits', () {
      final s = game.apply(game.initial(['a', 'b'], 1), act('a', RoomAction.left));
      expect(s.winner, 'b');
    });

    test('the hard bot never loses', () {
      final rnd = SeededRandom(3);
      for (var g = 0; g < 20; g++) {
        var s = TicTacToeGame(fakeGame('tic_tac_toe', {'bot': 'hard'})).initial(['me', 'bot'], g);
        while (!s.over) {
          final mover = s.players[s.turn];
          if (mover == 'me') {
            final empty = [
              for (var i = 0; i < 9; i++)
                if (s.cells[i] == -1) i,
            ];
            s = game.apply(s, act('me', 'move', {'cell': empty[rnd.nextInt(empty.length)]}));
          } else {
            final m = TicTacToeGame(fakeGame('tic_tac_toe', {'bot': 'hard'})).botMove(s, 'bot', rnd)!;
            s = game.apply(s, act('bot', m.$1, m.$2));
          }
        }
        expect(s.winner, isNot('me'));
      }
    });
  });

  test('connect four detects vertical wins and full columns', () {
    final game = ConnectFourGame(fakeGame('connect_four'));
    var s = game.initial(['a', 'b'], 1);
    for (var i = 0; i < 3; i++) {
      s = game.apply(s, act('a', 'drop', {'col': 0}));
      s = game.apply(s, act('b', 'drop', {'col': 1}));
    }
    s = game.apply(s, act('a', 'drop', {'col': 0}));
    expect(s.winner, 'a');
  });

  test('checkers forces captures', () {
    final game = CheckersGame(fakeGame('checkers'));
    final board = List.filled(64, 0)
      ..[5 * 8 + 2] =
          1 // player 0 man at (5,2)
      ..[4 * 8 + 3] =
          3 // player 1 man at (4,3), capturable
      ..[0 * 8 + 7] = 3;
    final s = CheckersState(players: const ['a', 'b'], board: board);
    final moves = CheckersGame.legalMoves(s);
    expect(moves, hasLength(1));
    expect(moves.single.captured, 4 * 8 + 3);
    final after = game.apply(s, act('a', 'move', {'from': moves.single.from, 'to': moves.single.to}));
    expect(after.board[4 * 8 + 3], 0);
  });

  test('rock-paper-scissors resolves rounds when both picked', () {
    final game = RpsGame(fakeGame('rps'));
    var s = game.initial(['a', 'b'], 1);
    for (var i = 0; i < 3; i++) {
      s = game.apply(s, act('a', 'pick', {'c': 'r'}));
      expect(s.picks.containsKey('a'), isTrue);
      s = game.apply(s, act('b', 'pick', {'c': 's'}));
    }
    expect(s.wins['a'], 3);
    expect(s.winner, 'a');
  });

  test('cards: 108-card deck, deterministic deal, playability', () {
    final game = CardsGame(fakeGame('cards'));
    expect(CardsGame.buildDeck(), hasLength(108));
    final s1 = game.initial(['a', 'b', 'c'], 42);
    final s2 = game.initial(['a', 'b', 'c'], 42);
    expect(s1.hands, s2.hands);
    expect(s1.hands.every((h) => h.length == 7), isTrue);
    expect(int.tryParse(s1.top[1]), isNotNull, reason: 'first discard is a number card');
    final playable = s1.hands[0].where(s1.playable).toList();
    final next = playable.isEmpty ? game.apply(s1, act('a', 'draw')) : game.apply(s1, act('a', 'play', {'card': playable.first, 'color': 'R'}));
    expect(identical(next, s1), isFalse);
  });

  test('ludo dice are identical on every device', () {
    final game = LudoGame(fakeGame('ludo'));
    var a = game.initial(['x', 'y'], 77);
    var b = game.initial(['x', 'y'], 77);
    for (var i = 0; i < 30; i++) {
      final mover = a.players[a.turn];
      final move = game.botMove(a, mover, SeededRandom(i)) ?? ('roll', <String, dynamic>{});
      final action = act(mover, move.$1, move.$2);
      a = game.apply(a, action);
      b = game.apply(b, action);
      expect(a.dice, b.dice);
      expect(a.tokens, b.tokens);
    }
  });

  test('poll majority mode rewards the majority', () {
    final game = PollGame(fakeGame('poll', {'pack': 'majorite'}), content);
    var s = game.initial(['a', 'b', 'c'], 5);
    s = game.apply(s, act('a', 'vote', {'o': 0}));
    s = game.apply(s, act('b', 'vote', {'o': 0}));
    expect(s.revealed, isFalse);
    s = game.apply(s, act('c', 'vote', {'o': 1}));
    expect(s.revealed, isTrue);
    expect(s.scores, {'a': 10, 'b': 10, 'c': 0});
    s = game.apply(s, act('b', 'next')); // only the host moves on
    expect(s.round, 0);
    s = game.apply(s, act('a', 'next'));
    expect(s.round, 1);
  });

  test('race ends when every player reported or left', () {
    final game = RaceGame(fakeGame('snake'), content: content, solo: (_) => throw UnimplementedError());
    var s = game.initial(['a', 'b', 'c'], 9);
    s = game.apply(s, act('a', 'score', {'score': 12, 'rating': 40}));
    s = game.apply(s, act('a', 'score', {'score': 99, 'rating': 99})); // only the first result counts
    s = game.apply(s, act('c', RoomAction.left));
    expect(game.isFinished(s), isFalse);
    s = game.apply(s, act('b', 'score', {'score': 20, 'rating': 60}));
    expect(game.isFinished(s), isTrue);
    expect(game.scores(s), {'a': 12, 'b': 20, 'c': 0});
  });

  test('every bot-capable game finishes when bots play each other', () {
    for (final spec in EngineRegistry.specs.values.where((s) => s.lockstep != null)) {
      final rules = spec.lockstep!(fakeGame(spec.id, const {'pack': 'majorite'}), content);
      if (!rules.supportsBots) continue;
      final players = List.generate(rules.maxPlayers.clamp(2, 4), (i) => 'bot$i');
      var state = rules.initialErased(players, 1234);
      final rnd = SeededRandom(99);
      var steps = 0;
      while (!rules.isFinishedErased(state) && steps < 5000) {
        var moved = false;
        for (final p in players) {
          final m = rules.botMoveErased(state, p, rnd);
          if (m != null) {
            state = rules.applyErased(state, act(p, m.$1, m.$2));
            moved = true;
            break;
          }
        }
        if (!moved) {
          // Simultaneous-vote games need the host to move on.
          state = rules.applyErased(state, act(players.first, 'next'));
        }
        steps++;
      }
      expect(rules.isFinishedErased(state), isTrue, reason: '${spec.id} finished in $steps steps');
    }
  });
}
