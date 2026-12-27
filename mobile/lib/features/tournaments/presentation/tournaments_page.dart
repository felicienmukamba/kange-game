import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/di.dart';
import '../../../core/error/failure.dart';
import '../../../core/presentation/load_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/data_views.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../data/tournament_repository.dart';

class TournamentsPage extends StatelessWidget {
  const TournamentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<List<Tournament>>(sl<TournamentRepository>().list)..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Tournois')),
        body: BlocBuilder<LoadCubit<List<Tournament>>, LoadState<List<Tournament>>>(
          builder: (context, s) {
            final list = s.data;
            final cubit = context.read<LoadCubit<List<Tournament>>>();
            if (list == null) {
              return s.loading ? const SkeletonList(count: 4, itemHeight: 150) : ErrorView(message: s.error ?? 'Erreur', onRetry: cubit.load);
            }
            if (list.isEmpty) {
              return EmptyView(
                icon: Icons.emoji_events_outlined,
                title: 'Aucun tournoi programmé',
                message: 'Les prochains tournois apparaîtront ici. Reviens bientôt.',
                action: AppButton.secondary(label: 'Actualiser', icon: Icons.refresh_rounded, expand: false, onPressed: cubit.load),
              );
            }
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, i) => _TournamentCard(tournament: list[i]),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TournamentCard extends StatefulWidget {
  const _TournamentCard({required this.tournament});

  final Tournament tournament;

  @override
  State<_TournamentCard> createState() => _TournamentCardState();
}

class _TournamentCardState extends State<_TournamentCard> {
  bool _busy = false;

  Future<void> _join() async {
    setState(() => _busy = true);
    try {
      final updated = await sl<TournamentRepository>().join(widget.tournament.id);
      if (!mounted) return;
      final cubit = context.read<LoadCubit<List<Tournament>>>();
      cubit.replace([for (final t in cubit.state.data!) t.id == updated.id ? updated : t]);
      showSnack(context, 'Inscription confirmée', success: true);
    } on Failure catch (f) {
      if (mounted) showSnack(context, f.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament;
    final statusColor = switch (t.status) {
      'ONGOING' => AppColors.success,
      'COMPLETED' => AppColors.textFaint,
      _ => AppColors.sky,
    };
    final full = t.maxParticipants > 0 && t.participants >= t.maxParticipants;
    return AppCard(
      onTap: () => showDetailSheet<void>(
        context,
        builder: (_) => _TournamentDetails(tournament: t, statusColor: statusColor),
      ),
      accent: t.status == 'ONGOING' ? AppColors.success : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Tag(t.statusLabel, color: statusColor, icon: t.status == 'ONGOING' ? Icons.circle : null),
              const SizedBox(width: 6),
              Tag(t.type == 'LEAGUE' ? 'Ligue' : 'Élimination'),
              const Spacer(),
              const CoinGlyph(size: 16),
              const SizedBox(width: 6),
              Text(groupedNumber(t.prizePool), style: AppType.number(17, color: AppColors.gold)),
            ],
          ),
          const SizedBox(height: 14),
          Text(t.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _Meta(icon: Icons.category_outlined, text: 'Thème ${t.topic}'),
              if (t.startsAt != null) _Meta(icon: Icons.schedule_rounded, text: DateFormat('EEE d MMM · HH:mm', 'fr').format(t.startsAt!)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text('${t.participants}', style: AppType.number(15)),
              Text(' / ${t.maxParticipants} inscrits', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 6),
          ProgressBar(value: t.maxParticipants == 0 ? 0 : t.participants / t.maxParticipants, color: statusColor),
          const SizedBox(height: 14),
          if (t.joined)
            Row(
              children: [
                const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success),
                const SizedBox(width: 6),
                Text('Tu es inscrit', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.success)),
                const Spacer(),
                if (t.status == 'ONGOING')
                  AppButton(label: 'Jouer', icon: Icons.play_arrow_rounded, compact: true, expand: false, onPressed: () => context.push('/quiz/${t.roomId}')),
              ],
            )
          else if (t.status == 'COMPLETED')
            Text('Tournoi terminé', style: Theme.of(context).textTheme.bodySmall)
          else
            AppButton(label: full ? 'Complet' : 'S\'inscrire', expand: true, loading: _busy, onPressed: full ? null : _join),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppColors.textFaint),
      const SizedBox(width: 5),
      Text(text, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

/// Full sheet for one tournament: format, schedule, prize and fill rate.
class _TournamentDetails extends StatelessWidget {
  const _TournamentDetails({required this.tournament, required this.statusColor});

  final Tournament tournament;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    final t = tournament;
    final fill = t.maxParticipants == 0 ? 0.0 : t.participants / t.maxParticipants;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DetailHeader(
          leading: IconTile(icon: t.type == 'LEAGUE' ? Icons.format_list_numbered_rounded : Icons.account_tree_outlined, color: statusColor, size: 56),
          overline: t.type == 'LEAGUE' ? 'Ligue' : 'Élimination directe',
          title: t.title,
          tags: [
            Tag(t.statusLabel, color: statusColor),
            if (t.joined) const Tag('Inscrit', color: AppColors.success, icon: Icons.check_rounded),
          ],
        ),
        const SizedBox(height: 18),
        MetricStrip(
          metrics: [
            Metric(compactNumber(t.prizePool), 'Cagnotte', color: AppColors.gold),
            Metric('${t.participants}', 'Inscrits', caption: 'sur ${t.maxParticipants}'),
            Metric('${(fill * 100).round()} %', 'Rempli'),
          ],
        ),
        const SizedBox(height: 22),
        GroupedSection(
          title: 'Informations',
          footer: 'La cagnotte est versée au vainqueur à la fin du tournoi, en coins virtuels.',
          children: [
            PropertyRow(label: 'Format', value: t.type == 'LEAGUE' ? 'Ligue, au cumul des points' : 'Élimination directe', icon: Icons.rule_rounded),
            PropertyRow(label: 'Thème des questions', value: t.topic, icon: Icons.category_outlined),
            PropertyRow(
              label: 'Début',
              value: t.startsAt == null ? 'Dès que la salle est pleine' : DateFormat('EEEE d MMMM · HH:mm', 'fr').format(t.startsAt!),
              icon: Icons.schedule_rounded,
            ),
            PropertyRow(label: 'Salle', value: t.roomId, icon: Icons.meeting_room_outlined),
          ],
        ),
        const SizedBox(height: 20),
        if (t.joined && t.status == 'ONGOING')
          AppButton(
            label: 'Rejoindre la partie',
            icon: Icons.play_arrow_rounded,
            onPressed: () {
              Navigator.pop(context);
              context.push('/quiz/${t.roomId}');
            },
          ),
      ],
    );
  }
}
