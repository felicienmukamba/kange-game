import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../games/engine/engine_registry.dart';
import '../../../games/engine/engine_visuals.dart';
import '../../domain/catalog.dart';

/// "N°07" — categories are presented as a numbered collection.
String categoryNumber(int id) => 'N°${id.toString().padLeft(2, '0')}';

/// Compact card for one challenge; tapping opens its detail page.
class GameTile extends StatelessWidget {
  const GameTile({super.key, required this.game, this.width = 160, this.category});

  final GameDefinition game;
  final double width;
  final GameCategory? category;

  @override
  Widget build(BuildContext context) {
    final visual = EngineVisuals.of(game.engine);
    final modes = EngineRegistry.of(game.engine).modes;
    return SizedBox(
      width: width,
      child: Pressable(
        onTap: () => context.push('/games/${game.id}'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpace.radius),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EngineGlyph(engine: game.engine, size: 36),
                  const Spacer(),
                  if (modes.contains(PlayMode.online)) const _ModeDot(icon: Icons.public_rounded),
                  if (modes.contains(PlayMode.live)) const _ModeDot(icon: Icons.sensors_rounded, color: AppColors.ember),
                ],
              ),
              const Spacer(),
              Text(game.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(height: 1.25)),
              const SizedBox(height: 4),
              Text(
                (category != null ? '${categoryNumber(category!.id)} · ${visual.family.label}' : visual.family.label).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.overline.copyWith(fontSize: 9.5, color: visual.color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeDot extends StatelessWidget {
  const _ModeDot({required this.icon, this.color = AppColors.textMuted});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Icon(icon, size: 15, color: color),
  );
}

/// Horizontal row of [GameTile]s, built lazily.
class GameCarousel extends StatelessWidget {
  const GameCarousel({super.key, required this.games, this.height = 136});

  final List<GameDefinition> games;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: games.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) => GameTile(game: games[i]),
      ),
    );
  }
}
