@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:rewify/core/utils/seeded_random.dart';
import 'package:rewify/features/catalog/domain/catalog.dart';
import 'package:rewify/features/games/engines/board/chess_game.dart';
import 'package:rewify/features/multiplayer/domain/lockstep.dart';
import 'package:rewify/features/multiplayer/presentation/local/local_match_cubit.dart';

/// Rules that must also hold once compiled to JavaScript:
/// `flutter test --platform chrome test/web_rules_test.dart`.
GameDefinition _game(String engine) => GameDefinition(id: 'c00-01', title: 'Test', categoryId: 0, engine: engine);

void main() {
  test('chess bot answers a human move', () {
    final game = ChessGame(_game('chess'));
    var s = game.initial(['me', 'bot'], 1);
    s = game.apply(s, const RoomAction(seq: 1, sender: 'me', type: 'move', data: {'from': 'b2', 'to': 'b3', 'promotion': 'q'}));
    expect(s.turn, 1);
    final move = game.botMove(s, 'bot', SeededRandom(5));
    expect(move, isNotNull);
    s = game.apply(s, RoomAction(seq: 2, sender: 'bot', type: move!.$1, data: move.$2));
    expect(s.turn, 0);
  });

  test('a local chess match against a bot progresses', () async {
    final cubit = LocalMatchCubit(game: ChessGame(_game('chess')), humans: ['me'], botCount: 1, seed: 3, botDelay: Duration.zero);
    cubit.act('move', {'from': 'e2', 'to': 'e4', 'promotion': 'q'});
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final s = cubit.state.gameState! as ChessState;
    expect(s.moves, 2, reason: 'the bot replied');
    await cubit.close();
  });
}
