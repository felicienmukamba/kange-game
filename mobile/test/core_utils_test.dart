import 'package:flutter_test/flutter_test.dart';
import 'package:rewify/core/realtime/server_clock.dart';
import 'package:rewify/core/utils/seeded_random.dart';
import 'package:rewify/core/utils/text_utils.dart';
import 'package:rewify/features/games/engines/logic/puzzle_logic.dart';

void main() {
  group('answer matching', () {
    test('ignores case, accents, punctuation and articles', () {
      expect(normalizeAnswer("L'Éponge !"), 'eponge');
      expect(answerMatches('la Côte d’Ivoire', ["Côte d'Ivoire"]), isTrue);
      expect(answerMatches('Kinshasa', ['Kinshasa']), isTrue);
    });

    test('forgives small typos on long words only', () {
      expect(answerMatches('elephnt', ['éléphant']), isTrue);
      expect(answerMatches('elefant', ['éléphant']), isFalse, reason: 'two typos on 8 letters is too many');
      expect(answerMatches('chien', ['chat']), isFalse);
      expect(answerMatches('', ['x']), isFalse);
    });
  });

  test('seeded random is deterministic and well spread', () {
    final a = SeededRandom(42), b = SeededRandom(42);
    final seqA = List.generate(50, (_) => a.nextInt(1000));
    final seqB = List.generate(50, (_) => b.nextInt(1000));
    expect(seqA, seqB);
    expect(seqA.toSet().length, greaterThan(40));
    final counts = List.filled(6, 0);
    final r = SeededRandom(7);
    for (var i = 0; i < 6000; i++) {
      counts[r.nextInt(6)]++;
    }
    expect(counts.every((c) => c > 850 && c < 1150), isTrue, reason: '$counts');
  });

  test('server clock compensates a wrong phone clock', () {
    var now = DateTime.fromMillisecondsSinceEpoch(1000);
    final clock = ServerClock(now: () => now);
    clock.sample(61000); // server is 60 s ahead
    expect(clock.nowMs(), 61000);
    now = DateTime.fromMillisecondsSinceEpoch(2000);
    expect(clock.until(70000), const Duration(seconds: 8));
    expect(clock.until(0), Duration.zero);
  });

  group('puzzles', () {
    for (final size in [4, 6, 9]) {
      test('sudoku $size×$size solution is valid and the puzzle has blanks', () {
        final s = Sudoku.generate(SeededRandom(size), size: size);
        expect(s.isSolved(s.solution), isTrue);
        expect(s.puzzle.where((v) => v == 0), isNotEmpty);
        for (var i = 0; i < s.puzzle.length; i++) {
          if (s.puzzle[i] != 0) expect(s.puzzle[i], s.solution[i]);
        }
      });
    }

    test('sliding puzzle is shuffled but solvable by construction', () {
      final b = SlidingBoard.shuffled(SeededRandom(3), 3);
      expect(b.isSolved, isFalse);
      expect(b.tiles.toSet(), {for (var i = 0; i < 9; i++) i});
    });

    test('generated questions always contain the answer exactly once', () {
      final rnd = SeededRandom(11);
      for (var level = 0; level < 20; level++) {
        for (final q in [mathQuestion(rnd, level), sequenceQuestion(rnd, level)]) {
          expect(q.options, hasLength(4));
          expect(q.options.toSet(), hasLength(4), reason: q.prompt);
          expect(q.answer, inInclusiveRange(0, 3));
        }
      }
    });
  });
}
