import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewify/core/theme/app_theme.dart';
import 'package:rewify/features/games/engine/engine_registry.dart';
import 'package:rewify/features/games/engine/game_run.dart';

import 'helpers.dart';

/// Mounts every engine (each solo widget and each multiplayer board) on a phone-sized
/// screen and lets it run a few seconds, failing on any layout or runtime error.
void main() {
  final content = loadContent();
  final catalog = loadCatalog();

  Future<void> pumpApp(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.7;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: child),
      ),
    );
  }

  for (final spec in EngineRegistry.specs.values.where((s) => s.solo != null)) {
    // Use a real catalogue entry so variants and packs are exercised.
    final game = catalog.games.firstWhere((g) => g.engine == spec.id, orElse: () => fakeGame(spec.id));
    testWidgets('solo engine "${spec.id}" renders and runs (${game.title})', (tester) async {
      GameOutcome? outcome;
      await pumpApp(tester, spec.solo!(GameRun(game: game, seed: 42, content: content, onFinish: (o) => outcome = o)));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(tester.takeException(), isNull);
      // Engines finishing on their own (timers) must produce a sane outcome.
      if (outcome != null) expect(outcome!.rating, inInclusiveRange(0, 100));
      // Let pending timers fire before the tree is torn down.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  for (final spec in EngineRegistry.specs.values.where((s) => s.lockstep != null)) {
    final game = catalog.games.firstWhere((g) => g.engine == spec.id, orElse: () => fakeGame(spec.id));
    testWidgets('multiplayer board "${spec.id}" renders its initial state', (tester) async {
      final rules = spec.lockstep!(game, content);
      final players = List.generate(rules.minPlayers.clamp(2, 4), (i) => 'joueur$i');
      final state = rules.initialErased(players, 7);
      await pumpApp(
        tester,
        Builder(
          builder: (context) => rules.render(context, state: state, me: players.first, players: players, send: (_, [_ = const {}]) {}),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
