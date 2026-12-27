import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/di.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../catalog/domain/catalog.dart';
import '../../catalog/presentation/catalog_cubit.dart';
import '../../catalog/presentation/widgets/game_tile.dart';
import '../../games/engine/engine_registry.dart';
import '../../games/engine/engine_visuals.dart';
import '../../live/presentation/live_list_cubit.dart';
import '../../live/presentation/pages/live_page.dart';
import '../../quests/presentation/quests_cubit.dart';
import '../../quests/presentation/quests_page.dart';

/// Ids of the catalogue's flagship games, shown first on the home screen.
const _featured = ['c07-01', 'c07-03', 'c02-01', 'c01-01', 'c17-02', 'c07-02', 'c09-06', 'c11-01', 'c08-02', 'c07-04', 'c25-04', 'c17-01'];

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 5) return 'Bonne nuit';
  if (h < 12) return 'Bonjour';
  if (h < 18) return 'Bon après-midi';
  return 'Bonsoir';
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LiveListCubit(sl())..start(),
      child: Scaffold(
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              context.read<AuthBloc>().add(const AuthProfileRefreshed());
              await Future.wait([context.read<QuestsCubit>().load(), context.read<LiveListCubit>().refresh()]);
            },
            child: BlocBuilder<CatalogCubit, CatalogState>(
              buildWhen: (a, b) => a.catalog != b.catalog,
              builder: (context, catalogState) {
                final catalog = catalogState.catalog;
                return ListView(
                  padding: const EdgeInsets.only(bottom: 32),
                  children: [
                    const _Header(),
                    const _LevelStrip(),
                    const _DailyBonus(),
                    if (catalog != null) _DailyChallenge(catalog: catalog),
                    const _LiveNow(),
                    if (catalog != null) ...[
                      SectionHeader(title: 'À jouer maintenant', overline: 'Populaires', actionLabel: 'Catalogue', onAction: () => context.go('/games')),
                      GameCarousel(games: [for (final id in _featured) ?catalog.byId(id)]),
                    ],
                    const _QuestsPreview(),
                    if (catalog != null) _Collections(catalog: catalog),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          const BrandLogo(height: 32),
          const Spacer(),
          if (user != null) CoinBadge(coins: user.coins, onTap: () => context.push('/marketplace')),
          IconButton(tooltip: 'Classement', onPressed: () => context.push('/leaderboard'), icon: const Icon(Icons.leaderboard_outlined)),
          IconButton(tooltip: 'Quêtes', onPressed: () => context.push('/quests'), icon: const Icon(Icons.flag_outlined)),
        ],
      ),
    );
  }
}

class _LevelStrip extends StatelessWidget {
  const _LevelStrip();

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    if (user == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.go('/profile'),
            child: UserAvatar(name: user.username, avatar: user.avatar, size: 52),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_greeting()},', style: Theme.of(context).textTheme.bodySmall),
                Text(user.username, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('NIV. ${user.level}', style: AppType.number(12, color: AppColors.volt)),
                    const SizedBox(width: 10),
                    Expanded(child: ProgressBar(value: user.levelProgress)),
                    const SizedBox(width: 10),
                    Text(
                      '${groupedNumber(user.xp % 1000)} / 1 000 XP',
                      style: AppType.number(11.5, color: AppColors.textMuted, weight: FontWeight.w500),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyBonus extends StatelessWidget {
  const _DailyBonus();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<QuestsCubit, QuestsState>(
      builder: (context, s) {
        final board = s.board;
        if (board == null || !board.dailyBonusAvailable) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: DailyBonusCard(board: board, busy: s.busy == 'daily'),
        );
      },
    );
  }
}

class _DailyChallenge extends StatelessWidget {
  const _DailyChallenge({required this.catalog});

  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final playable = catalog.playable.toList();
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day).difference(DateTime(2024)).inDays;
    final game = playable[(day * 7919) % playable.length];
    final spec = EngineRegistry.of(game.engine);
    final visual = EngineVisuals.of(game.engine);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: AppCard(
        onTap: () => context.push('/games/${game.id}'),
        padding: const EdgeInsets.all(18),
        borderColor: AppColors.lineStrong,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('DÉFI DU JOUR · ${DateFormat('d MMMM', 'fr').format(now).toUpperCase()}', style: AppType.overline.copyWith(color: AppColors.volt)),
                const Spacer(),
                EngineGlyph(engine: game.engine, size: 34),
              ],
            ),
            const SizedBox(height: 10),
            Text(game.title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text('${spec.name} · ${visual.family.label}', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            AppButton(label: 'Relever le défi', icon: Icons.play_arrow_rounded, compact: true, onPressed: () => context.push('/games/${game.id}')),
          ],
        ),
      ),
    );
  }
}

class _LiveNow extends StatelessWidget {
  const _LiveNow();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LiveListCubit, LiveListState>(
      builder: (context, s) {
        if (s.lives.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'En direct',
              overline: '${s.lives.length} live${s.lives.length > 1 ? 's' : ''}',
              actionLabel: 'Tout voir',
              onAction: () => context.go('/live'),
            ),
            SizedBox(
              height: 186,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: s.lives.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) => LiveCard(live: s.lives[i], width: 250),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _QuestsPreview extends StatelessWidget {
  const _QuestsPreview();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<QuestsCubit, QuestsState>(
      builder: (context, s) {
        final board = s.board;
        if (board == null) return const SizedBox.shrink();
        final quests = [...board.quests.where((q) => !q.claimed)]..sort((a, b) => (b.claimable ? 1 : 0).compareTo(a.claimable ? 1 : 0));
        if (quests.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: 'Quêtes du jour', overline: 'Remise à zéro à minuit', actionLabel: 'Toutes', onAction: () => context.push('/quests')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [for (final q in quests.take(3)) QuestTile(quest: q, busy: s.busy == q.id)],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Collections extends StatelessWidget {
  const _Collections({required this.catalog});

  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'Collections', overline: '${catalog.categories.length} thèmes', actionLabel: 'Toutes', onAction: () => context.go('/games')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in catalog.categories.take(18))
                ActionChip(
                  avatar: Text(categoryNumber(c.id), style: AppType.number(11, color: AppColors.volt)),
                  label: Text(c.name),
                  onPressed: () => context.push('/categories/${c.id}'),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
    );
  }
}
