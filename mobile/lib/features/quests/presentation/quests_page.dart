import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../data/quest_repository.dart';
import 'quests_cubit.dart';

/// Quest ids mapped to icons (the API sends an emoji we don't use in the UI).
IconData questIcon(String id) => switch (id) {
  'play3' => Icons.sports_esports_rounded,
  'play10' => Icons.local_fire_department_rounded,
  'win1' => Icons.emoji_events_rounded,
  'post1' => Icons.edit_note_rounded,
  'live1' => Icons.sensors_rounded,
  'gift1' => Icons.redeem_rounded,
  _ => Icons.flag_rounded,
};

class QuestsPage extends StatelessWidget {
  const QuestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quêtes du jour')),
      body: BlocConsumer<QuestsCubit, QuestsState>(
        listenWhen: (a, b) => (b.error != null && a.error != b.error) || (b.lastReward != null && a.lastReward != b.lastReward),
        listener: (context, s) {
          if (s.error != null) showSnack(context, s.error!, error: true);
          if (s.lastReward != null) showSnack(context, '+${s.lastReward} coins ajoutés à ton solde', success: true);
        },
        builder: (context, s) {
          final board = s.board;
          if (board == null) {
            return s.loading
                ? const SkeletonList(count: 5, itemHeight: 88)
                : ErrorView(message: s.error ?? 'Erreur', onRetry: context.read<QuestsCubit>().load);
          }
          final done = board.quests.where((q) => q.claimed).length;
          return RefreshIndicator(
            onRefresh: context.read<QuestsCubit>().load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                DailyBonusCard(board: board, busy: s.busy == 'daily'),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(child: Text('Missions', style: Theme.of(context).textTheme.titleLarge)),
                    Text('$done / ${board.quests.length}', style: AppType.number(14, color: AppColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Elles se renouvellent chaque jour à minuit (UTC).', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 14),
                for (final q in board.quests) QuestTile(quest: q, busy: s.busy == q.id),
              ],
            ),
          );
        },
      ),
    );
  }
}

class DailyBonusCard extends StatelessWidget {
  const DailyBonusCard({super.key, required this.board, this.busy = false});

  final QuestBoard board;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final available = board.dailyBonusAvailable;
    // Days already secured in the 7-day cycle; today's slot lights up once claimed.
    final filled = board.streak.clamp(0, 7);
    return AppCard(
      accent: available ? AppColors.ember : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconTile(icon: Icons.local_fire_department_rounded, color: AppColors.ember),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Série de ${board.streak} jour${board.streak > 1 ? 's' : ''}', style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      available ? 'Bonus du jour disponible : +${board.dailyBonusAmount} coins' : 'Bonus récupéré. Reviens demain pour prolonger ta série.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var d = 1; d <= 7; d++) ...[
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: d <= filled ? AppColors.ember : (d == filled + 1 && available ? AppColors.tint(AppColors.ember, 0.5) : AppColors.line),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'J$d',
                        style: AppType.number(10, color: d <= filled ? AppColors.text : AppColors.textFaint, weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                if (d < 7) const SizedBox(width: 4),
              ],
            ],
          ),
          if (available) ...[
            const SizedBox(height: 14),
            AppButton(
              label: 'Récupérer +${board.dailyBonusAmount}',
              icon: Icons.redeem_rounded,
              compact: true,
              loading: busy,
              onPressed: context.read<QuestsCubit>().claimDailyBonus,
            ),
          ],
        ],
      ),
    );
  }
}

class QuestTile extends StatelessWidget {
  const QuestTile({super.key, required this.quest, this.busy = false});

  final Quest quest;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final color = quest.claimed ? AppColors.textFaint : (quest.completed ? AppColors.volt : AppColors.textMuted);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconTile(icon: questIcon(quest.id), color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(quest.title, style: Theme.of(context).textTheme.titleSmall)),
                      const CoinGlyph(size: 13),
                      const SizedBox(width: 4),
                      Text('+${quest.reward}', style: AppType.number(13, color: AppColors.gold)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(quest.description, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ProgressBar(value: quest.progress / quest.target, color: quest.completed ? AppColors.volt : AppColors.textMuted),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${quest.progress}/${quest.target}',
                        style: AppType.number(12, color: AppColors.textMuted, weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (quest.claimed)
              const Icon(Icons.check_circle_rounded, color: AppColors.textFaint)
            else
              SizedBox(
                width: 92,
                child: AppButton(
                  label: quest.claimable ? 'Récupérer' : 'En cours',
                  compact: true,
                  loading: busy,
                  style: quest.claimable ? AppButtonStyle.primary : AppButtonStyle.secondary,
                  onPressed: quest.claimable ? () => context.read<QuestsCubit>().claim(quest) : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
