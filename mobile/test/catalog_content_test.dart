import 'package:flutter_test/flutter_test.dart';
import 'package:rewify/features/games/engine/engine_registry.dart';

import 'helpers.dart';

void main() {
  final catalog = loadCatalog();
  final content = loadContent();

  group('catalogue', () {
    test('contains the 1000 challenges in 97 categories', () {
      expect(catalog.games, hasLength(1000));
      expect(catalog.categories, hasLength(97));
      expect(catalog.games.map((g) => g.id).toSet(), hasLength(1000), reason: 'ids are unique');
      for (final c in catalog.categories) {
        expect(catalog.inCategory(c.id), isNotEmpty, reason: 'category ${c.name} has games');
      }
    });

    test('every challenge maps to a registered engine with something to do', () {
      for (final g in catalog.games) {
        expect(EngineRegistry.specs.containsKey(g.engine), isTrue, reason: '${g.id} ${g.title} → ${g.engine}');
        final spec = EngineRegistry.of(g.engine);
        if (spec.isFeature) {
          expect(g.cfgStr('route'), isNotNull, reason: '${g.id} feature needs a route');
        } else {
          expect(spec.modes, isNotEmpty, reason: '${g.id} must be playable');
        }
      }
    });

    test('feature links only target existing screens', () {
      const routes = {'/home', '/games', '/live', '/social', '/profile', '/leaderboard', '/marketplace', '/tournaments', '/creator', '/quests', '/settings'};
      for (final g in catalog.games.where((g) => g.engine == 'feature')) {
        expect(routes, contains(g.cfgStr('route')), reason: g.title);
      }
    });

    test('most of the catalogue is actually playable', () {
      expect(catalog.playable.length, greaterThan(700));
    });

    test('online play is available for every engine except camera and feature', () {
      for (final spec in EngineRegistry.specs.values) {
        if (spec.id == 'feature' || spec.id == 'performance') continue;
        expect(spec.modes, contains(PlayMode.online), reason: spec.id);
        final game = fakeGame(spec.id, {'topic': 'culture'});
        if (spec.online != OnlineKind.quizRoom) {
          expect(EngineRegistry.onlineGame(game, content), isNotNull, reason: spec.id);
        }
      }
    });
  });

  group('content referenced by the catalogue exists', () {
    test('quiz topics', () {
      for (final g in catalog.games.where((g) => g.engine == 'quiz')) {
        final topic = g.cfgStr('topic') ?? 'culture';
        expect(content.quiz.containsKey(topic), isTrue, reason: '${g.title} → $topic');
      }
    });

    test('quiz questions are well formed', () {
      content.quiz.forEach((topic, items) {
        expect(items.length, greaterThanOrEqualTo(10), reason: topic);
        for (final q in items) {
          expect(q.options, hasLength(4), reason: q.question);
          expect(q.answer, inInclusiveRange(0, 3), reason: q.question);
          expect(q.options.toSet(), hasLength(4), reason: 'duplicate options in ${q.question}');
        }
      });
    });

    test('guess packs', () {
      for (final g in catalog.games.where((g) => g.engine == 'guess')) {
        final pack = g.cfgStr('pack') ?? 'devinettes';
        expect(content.guess.containsKey(pack), isTrue, reason: '${g.title} → $pack');
      }
    });

    test('poll packs', () {
      for (final g in catalog.games.where((g) => g.engine == 'poll')) {
        final pack = g.cfgStr('pack');
        if (pack != null) expect(content.polls.containsKey(pack), isTrue, reason: '${g.title} → $pack');
      }
      for (final item in content.pollPack('personnalite')) {
        expect(item.options.every((o) => o.contains('|')), isTrue, reason: 'personality options carry a trait');
      }
    });

    test('performance themes and true/false packs', () {
      for (final g in catalog.games) {
        if (g.engine == 'performance') {
          expect(content.performance.containsKey(g.cfgStr('theme')), isTrue, reason: '${g.title} → ${g.cfgStr('theme')}');
        }
        if (g.engine == 'true_false' && g.cfgStr('pack') != null) {
          expect(content.trueFalse.containsKey(g.cfgStr('pack')), isTrue, reason: g.title);
        }
      }
    });

    test('word lists', () {
      expect(content.hangman.values.expand((w) => w).length, greaterThan(80));
      for (final w in content.hangman.values.expand((w) => w)) {
        expect(RegExp(r'^[A-Z ]+$').hasMatch(w), isTrue, reason: 'hangman word "$w" uses plain capitals');
      }
      expect(content.pixel.every((p) => p.decoys.length >= 3), isTrue);
      expect(content.drawing.length, greaterThan(20));
    });
  });
}
