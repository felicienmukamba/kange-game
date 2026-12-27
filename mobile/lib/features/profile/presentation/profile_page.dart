import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di.dart';
import '../../../core/error/failure.dart';
import '../../../core/presentation/load_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/data_views.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/domain/auth_repository.dart';
import '../../auth/domain/user_profile.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../catalog/presentation/catalog_cubit.dart';
import '../../games/engine/engine_visuals.dart';
import '../../play/data/scores_repository.dart';

/// Emoji avatars the player can pick (user content, shown inside a neutral disc).
const avatarChoices = ['🦁', '🐯', '🦊', '🐼', '🐸', '🦅', '🐉', '🦄', '🥷', '🧙', '🤖', '👽', '👑', '⚽', '🎮', '🎤', '🔥', '⚡', '🌍', '💎'];

IconData roleIcon(UserRole role) => switch (role) {
  UserRole.streamer => Icons.sensors_rounded,
  UserRole.creator => Icons.construction_rounded,
  UserRole.moderator => Icons.shield_rounded,
  UserRole.admin => Icons.admin_panel_settings_rounded,
  UserRole.player => Icons.sports_esports_rounded,
};

/// The signed-in player's profile: identity, progression, shortcuts and favourite games.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LoadCubit<List<GameStat>>(sl<ScoresRepository>().myStats)..load(),
      child: BlocBuilder<AuthBloc, AuthState>(
        buildWhen: (a, b) => a.user != b.user,
        builder: (context, auth) {
          final user = auth.user;
          if (user == null) return const Scaffold(body: LoadingView());
          return Scaffold(
            appBar: AppBar(
              title: const Text('Profil'),
              actions: [IconButton(tooltip: 'Paramètres', icon: const Icon(Icons.settings_outlined), onPressed: () => context.push('/settings'))],
            ),
            body: RefreshIndicator(
              onRefresh: () async {
                context.read<AuthBloc>().add(const AuthProfileRefreshed());
                await context.read<LoadCubit<List<GameStat>>>().load();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  ProfileHeader(
                    username: user.username,
                    avatar: user.avatar,
                    bio: user.bio,
                    role: user.role,
                    level: user.level,
                    onEdit: () => _edit(context, user),
                  ),
                  const SizedBox(height: 20),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('Niveau ${user.level}', style: Theme.of(context).textTheme.titleMedium),
                            const Spacer(),
                            Text('${user.xpToNextLevel} XP avant le niveau ${user.level + 1}', style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ProgressBar(value: user.levelProgress, height: 8),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  StatsGrid(
                    stats: [
                      (groupedNumber(user.coins), 'Coins', Icons.toll_rounded),
                      (compactNumber(user.xp), 'XP total', Icons.bolt_rounded),
                      ('${user.gamesPlayed}', 'Parties', Icons.sports_esports_rounded),
                      ('${user.wins}', 'Victoires', Icons.emoji_events_outlined),
                      ('${(user.winRate * 100).round()} %', 'Taux de victoire', Icons.percent_rounded),
                      ('${user.dailyStreak} j', 'Série', Icons.local_fire_department_rounded),
                    ],
                  ),
                  const SectionHeader(title: 'Raccourcis', padding: EdgeInsets.fromLTRB(0, 28, 0, 12)),
                  NavRow(
                    icon: Icons.flag_rounded,
                    title: 'Quêtes du jour',
                    subtitle: 'Missions et bonus quotidien',
                    color: AppColors.volt,
                    onTap: () => context.push('/quests'),
                  ),
                  const SizedBox(height: 8),
                  NavRow(
                    icon: Icons.storefront_rounded,
                    title: 'Boutique',
                    subtitle: 'Objets et badges',
                    color: AppColors.gold,
                    onTap: () => context.push('/marketplace'),
                  ),
                  const SizedBox(height: 8),
                  NavRow(icon: Icons.leaderboard_rounded, title: 'Classement', subtitle: 'Ta position mondiale', onTap: () => context.push('/leaderboard')),
                  const SizedBox(height: 8),
                  NavRow(icon: Icons.emoji_events_rounded, title: 'Tournois', subtitle: 'Compétitions et finales', onTap: () => context.push('/tournaments')),
                  const SizedBox(height: 8),
                  NavRow(
                    icon: Icons.construction_rounded,
                    title: 'Creator Studio',
                    subtitle: 'Crée tes défis et cagnottes',
                    onTap: () => context.push('/creator'),
                  ),
                  const SectionHeader(title: 'Mes jeux', overline: 'Les plus joués', padding: EdgeInsets.fromLTRB(0, 28, 0, 12)),
                  const _FavoriteGames(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _edit(BuildContext context, UserProfile user) async {
    final bio = TextEditingController(text: user.bio ?? '');
    var avatar = user.avatar;
    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Modifier le profil', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              const Text('AVATAR', style: AppType.overline),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final a in avatarChoices)
                    GestureDetector(
                      onTap: () => setState(() => avatar = a),
                      child: Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(AppSpace.radius),
                          border: Border.all(color: avatar == a ? AppColors.volt : AppColors.line, width: avatar == a ? 2 : 1),
                        ),
                        child: Text(a, style: const TextStyle(fontSize: 24)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: bio,
                maxLength: 280,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Bio', hintText: 'Quelques mots sur toi'),
              ),
              const SizedBox(height: 8),
              AppButton(label: 'Enregistrer', onPressed: () => Navigator.pop(context, true)),
            ],
          ),
        ),
      ),
    );
    if (save == true && context.mounted) {
      try {
        final updated = await sl<AuthRepository>().updateProfile(avatar: avatar ?? '', bio: bio.text);
        if (context.mounted) {
          context.read<AuthBloc>().add(AuthProfileUpdated(updated));
          showSnack(context, 'Profil mis à jour', success: true);
        }
      } on Failure catch (f) {
        if (context.mounted) showSnack(context, f.message, error: true);
      }
    }
    bio.dispose();
  }
}

class _FavoriteGames extends StatelessWidget {
  const _FavoriteGames();

  @override
  Widget build(BuildContext context) {
    final catalog = context.select((CatalogCubit c) => c.state.catalog);
    return BlocBuilder<LoadCubit<List<GameStat>>, LoadState<List<GameStat>>>(
      builder: (context, s) {
        final stats = s.data;
        if (stats == null) {
          return s.loading
              ? const SizedBox(height: 220, child: SkeletonList(count: 3, padding: EdgeInsets.zero))
              : Text(s.error ?? '', style: Theme.of(context).textTheme.bodySmall);
        }
        if (stats.isEmpty) {
          return AppCard(
            child: Row(
              children: [
                const IconTile(icon: Icons.sports_esports_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Joue à quelques défis : tes jeux préférés et tes records apparaîtront ici.', style: Theme.of(context).textTheme.bodySmall),
                ),
              ],
            ),
          );
        }
        final total = stats.fold<int>(0, (sum, st) => sum + st.plays);
        return AppDataTable<GameStat>(
          rows: stats.take(12).toList(),
          initialSort: 1,
          onRowTap: (stat) => catalog?.byId(stat.gameId) == null ? null : context.push('/games/${stat.gameId}'),
          footer: '$total partie${total > 1 ? 's' : ''} jouée${total > 1 ? 's' : ''} au total.',
          columns: [
            TableColumn(
              label: 'Jeu',
              flex: 6,
              cell: (context, stat) {
                final game = catalog?.byId(stat.gameId);
                return Row(
                  children: [
                    if (game == null) const IconTile(icon: Icons.sports_esports_rounded, size: 30) else EngineGlyph(engine: game.engine, size: 30),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(game?.title ?? stat.gameId, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                    ),
                  ],
                );
              },
            ),
            TableColumn.text(label: 'Parties', value: (st) => groupedNumber(st.plays), numeric: true, flex: 2, sortBy: (st) => st.plays),
            TableColumn.text(
              label: 'Record',
              value: (st) => groupedNumber(st.best),
              numeric: true,
              flex: 3,
              sortBy: (st) => st.best,
              color: (_) => AppColors.volt,
            ),
          ],
        );
      },
    );
  }
}

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.username, this.avatar, this.bio, required this.role, required this.level, this.onEdit});

  final String username;
  final String? avatar;
  final String? bio;
  final UserRole role;
  final int level;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UserAvatar(name: username, avatar: avatar, size: 76),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(username, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Tag(role.label, color: AppColors.textMuted, icon: roleIcon(role)),
                  Tag('Niveau $level', color: AppColors.volt),
                ],
              ),
              if (bio != null && bio!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(bio!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
              ],
              if (onEdit != null) ...[
                const SizedBox(height: 4),
                AppButton.ghost(label: 'Modifier le profil', icon: Icons.edit_outlined, onPressed: onEdit, compact: true),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class StatsGrid extends StatelessWidget {
  const StatsGrid({super.key, required this.stats});

  final List<(String, String, IconData)> stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth > 560 ? 6 : 3;
        final width = (box.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, label, icon) in stats)
              SizedBox(
                width: width,
                child: StatTile(value: value, label: label, icon: icon),
              ),
          ],
        );
      },
    );
  }
}
