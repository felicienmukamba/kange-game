import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../games/engine/game_run.dart';
import '../../data/scores_repository.dart';

/// End-of-game screen: outcome, rewards and next actions.
class ResultView extends StatelessWidget {
  const ResultView({
    super.key,
    required this.title,
    required this.outcome,
    this.result,
    this.submitting = false,
    this.error,
    this.onReplay,
    this.onOnline,
    this.onShare,
    required this.onExit,
  });

  final String title;
  final GameOutcome outcome;
  final ScoreResult? result;
  final bool submitting;
  final String? error;
  final VoidCallback? onReplay;
  final VoidCallback? onOnline;
  final VoidCallback? onShare;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = result;
    final accent = outcome.won ? AppColors.volt : AppColors.text;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Text(outcome.won ? 'VICTOIRE' : 'PARTIE TERMINÉE', style: AppType.overline.copyWith(color: accent, fontSize: 12)),
            const SizedBox(height: 6),
            Text(title, style: theme.textTheme.titleMedium?.copyWith(color: AppColors.textMuted)),
            const SizedBox(height: 18),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: outcome.score.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(groupedNumber(v.round()), style: AppType.number(72, color: accent)),
            ),
            Text('points', style: theme.textTheme.bodySmall),
            if (outcome.summary != null) ...[const SizedBox(height: 14), Text(outcome.summary!, style: theme.textTheme.titleMedium)],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: StatTile(value: '${outcome.rating} %', label: 'Performance', icon: Icons.speed_rounded),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatTile(value: r == null ? '—' : '#${r.rank}', label: 'Rang du jeu', icon: Icons.leaderboard_rounded),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: StatTile(value: r == null ? '—' : groupedNumber(r.best), label: 'Record', icon: Icons.emoji_events_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (submitting)
              const AppCard(
                child: Row(
                  children: [
                    SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 12),
                    Text('Enregistrement du score…'),
                  ],
                ),
              )
            else if (r != null)
              AppCard(
                accent: AppColors.volt,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.newRecord ? 'Nouveau record personnel' : 'Récompenses', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 2),
                          Text('Niveau ${r.level} · ${groupedNumber(r.coins)} coins au total', style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    Text('+${r.xpGained} XP', style: AppType.number(16, color: AppColors.volt)),
                    const SizedBox(width: 14),
                    const CoinGlyph(size: 15),
                    const SizedBox(width: 4),
                    Text('+${r.coinsGained}', style: AppType.number(16, color: AppColors.gold)),
                  ],
                ),
              )
            else if (error != null)
              AppCard(
                accent: AppColors.warning,
                child: Text('Score non enregistré : $error', style: theme.textTheme.bodySmall?.copyWith(color: AppColors.text)),
              ),
            if (outcome.details.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('DÉTAILS', style: AppType.overline),
              const SizedBox(height: 8),
              for (final d in outcome.details)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(d, style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
                ),
            ],
            const SizedBox(height: AppSpace.xl),
            if (onReplay != null) AppButton(label: 'Rejouer', icon: Icons.replay_rounded, onPressed: onReplay),
            if (onOnline != null) ...[
              const SizedBox(height: 8),
              AppButton.secondary(label: 'Défier des joueurs en ligne', icon: Icons.public_rounded, onPressed: onOnline),
            ],
            if (onShare != null) ...[
              const SizedBox(height: 8),
              AppButton.secondary(label: 'Partager dans le fil', icon: Icons.ios_share_rounded, onPressed: onShare),
            ],
            const SizedBox(height: 8),
            Center(
              child: AppButton.ghost(label: 'Quitter', onPressed: onExit),
            ),
          ],
        ),
      ),
    );
  }
}
