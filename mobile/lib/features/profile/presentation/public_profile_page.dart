import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../app/di.dart';
import '../../../core/presentation/load_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/data_views.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/domain/user_profile.dart';
import '../../leaderboard/data/leaderboard_repository.dart';
import 'profile_page.dart';

class PublicProfilePage extends StatelessWidget {
  const PublicProfilePage({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<PublicProfile>(() => sl<LeaderboardRepository>().profile(username))..load(),
      child: Scaffold(
        appBar: AppBar(),
        body: BlocBuilder<LoadCubit<PublicProfile>, LoadState<PublicProfile>>(
          builder: (context, s) {
            final p = s.data;
            if (p == null) {
              return s.loading
                  ? const SkeletonList(count: 4)
                  : ErrorView(message: s.error ?? 'Joueur introuvable', onRetry: context.read<LoadCubit<PublicProfile>>().load);
            }
            final winRate = p.gamesPlayed == 0 ? 0 : (p.wins * 100 / p.gamesPlayed).round();
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                ProfileHeader(username: p.username, avatar: p.avatar, bio: p.bio, role: UserRole.parse(p.role), level: p.level),
                const SizedBox(height: 20),
                MetricStrip(
                  metrics: [
                    Metric('#${groupedNumber(p.rank)}', 'Rang', color: p.rank <= 10 ? AppColors.volt : null),
                    Metric('${p.level}', 'Niveau'),
                    Metric(compactNumber(p.xp), 'XP'),
                    Metric('$winRate %', 'Victoires'),
                  ],
                ),
                const SizedBox(height: 24),
                GroupedSection(
                  title: 'Statistiques',
                  children: [
                    PropertyRow(label: 'Parties jouées', value: groupedNumber(p.gamesPlayed), icon: Icons.sports_esports_outlined, numeric: true),
                    PropertyRow(
                      label: 'Victoires',
                      value: groupedNumber(p.wins),
                      icon: Icons.emoji_events_outlined,
                      numeric: true,
                      valueColor: AppColors.success,
                    ),
                    PropertyRow(
                      label: 'Autres résultats',
                      value: groupedNumber((p.gamesPlayed - p.wins).clamp(0, 1 << 30)),
                      icon: Icons.remove_circle_outline_rounded,
                      numeric: true,
                    ),
                    PropertyRow(
                      label: 'Taux de victoire',
                      icon: Icons.percent_rounded,
                      valueWidget: SizedBox(
                        width: 120,
                        child: Row(
                          children: [
                            Expanded(
                              child: ProgressBar(value: winRate / 100, color: AppColors.success),
                            ),
                            const SizedBox(width: 8),
                            Text('$winRate %', style: AppType.number(14, weight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                GroupedSection(
                  title: 'Compte',
                  children: [
                    PropertyRow(label: 'Rôle', value: UserRole.parse(p.role).label, icon: roleIcon(UserRole.parse(p.role))),
                    PropertyRow(label: 'XP cumulée', value: groupedNumber(p.xp), icon: Icons.bolt_rounded, numeric: true),
                    if (p.createdAt != null)
                      PropertyRow(label: 'Membre depuis', value: DateFormat('d MMMM yyyy', 'fr').format(p.createdAt!), icon: Icons.calendar_today_outlined),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
