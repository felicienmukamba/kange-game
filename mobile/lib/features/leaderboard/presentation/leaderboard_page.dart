import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di.dart';
import '../../../core/presentation/load_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/data_views.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../data/leaderboard_repository.dart';

typedef _Board = ({List<LeaderboardEntry> top, int myRank});

class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = sl<LeaderboardRepository>();
    return BlocProvider(
      create: (_) => LoadCubit<_Board>(() async {
        final results = await Future.wait([repo.global(limit: 50), repo.myRank()]);
        return (top: results[0] as List<LeaderboardEntry>, myRank: results[1] as int);
      })..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Classement mondial')),
        body: BlocBuilder<LoadCubit<_Board>, LoadState<_Board>>(
          builder: (context, s) {
            final data = s.data;
            if (data == null) {
              return s.loading ? const SkeletonList(count: 8) : ErrorView(message: s.error ?? 'Erreur', onRetry: context.read<LoadCubit<_Board>>().load);
            }
            final me = context.select((AuthBloc b) => b.state.user);
            final top = data.top;
            if (top.isEmpty) return const EmptyView(icon: Icons.leaderboard_outlined, title: 'Classement vide', message: 'Joue une partie pour y apparaître.');
            return RefreshIndicator(
              onRefresh: context.read<LoadCubit<_Board>>().load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  if (me != null)
                    AppCard(
                      accent: AppColors.volt,
                      child: Row(
                        children: [
                          UserAvatar(name: me.username, avatar: me.avatar, size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('TA POSITION', style: AppType.overline),
                                Text('#${groupedNumber(data.myRank)}', style: AppType.number(26, color: AppColors.volt)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(groupedNumber(me.xp), style: AppType.number(18)),
                              Text('XP', style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 20),
                  if (top.length >= 3) _Podium(top: top.take(3).toList()),
                  const SizedBox(height: 24),
                  AppDataTable<LeaderboardEntry>(
                    rows: top,
                    initialSort: 4,
                    onRowTap: (e) => context.push('/users/${e.username}'),
                    highlight: (e) => e.username == me?.username,
                    footer: 'Top ${top.length} · touche une colonne pour trier · XP cumulée toutes saisons.',
                    columns: [
                      TableColumn(
                        label: '#',
                        width: 34,
                        cell: (_, e) => RankBadge(rank: e.rank, size: 24),
                        sortBy: (e) => -e.rank,
                      ),
                      TableColumn(
                        label: 'Joueur',
                        flex: 5,
                        cell: (_, e) => PersonCell(name: e.username, avatar: e.avatar, caption: 'Niveau ${e.level}', highlighted: e.username == me?.username),
                      ),
                      TableColumn.text(
                        label: 'Parties',
                        value: (e) => groupedNumber(e.gamesPlayed),
                        numeric: true,
                        flex: 2,
                        sortBy: (e) => e.gamesPlayed,
                        minTableWidth: 420,
                      ),
                      TableColumn.text(label: 'Vict.', value: (e) => groupedNumber(e.wins), numeric: true, flex: 2, sortBy: (e) => e.wins, minTableWidth: 340),
                      TableColumn.text(
                        label: 'XP',
                        value: (e) => compactNumber(e.score),
                        numeric: true,
                        flex: 2,
                        sortBy: (e) => e.score,
                        color: (e) => e.rank <= 3 ? AppColors.volt : null,
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.top});

  final List<LeaderboardEntry> top;

  @override
  Widget build(BuildContext context) {
    Widget step(LeaderboardEntry e, double height) => Expanded(
      child: GestureDetector(
        onTap: () => context.push('/users/${e.username}'),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            UserAvatar(name: e.username, avatar: e.avatar, size: 52),
            const SizedBox(height: 8),
            Text(e.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
            Text(
              '${compactNumber(e.score)} XP',
              style: AppType.number(12, color: AppColors.textMuted, weight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            Container(
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.line),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              ),
              child: RankBadge(rank: e.rank, size: 30),
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      height: 230,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [step(top[1], 72), step(top[0], 100), step(top[2], 54)]),
    );
  }
}
