import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/data_views.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../games/engine/engine_registry.dart';
import '../../../games/engine/engine_visuals.dart';
import '../../../multiplayer/data/room_repository.dart';
import '../../../play/data/scores_repository.dart';
import '../../domain/catalog.dart';
import '../catalog_cubit.dart';
import '../widgets/game_tile.dart';

/// Quiz arena shared by everyone who opens this game online.
String quizRoomFor(GameDefinition game, {String? suffix}) {
  final topic = game.cfgStr('topic') ?? 'culture';
  return '$topic-${game.id}${suffix == null ? '' : '-$suffix'}';
}

String _randomCode() {
  const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
  final r = Random.secure();
  return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
}

class GameDetailPage extends StatefulWidget {
  const GameDetailPage({super.key, required this.gameId});

  final String gameId;

  @override
  State<GameDetailPage> createState() => _GameDetailPageState();
}

class _GameDetailPageState extends State<GameDetailPage> {
  late final Future<List<GameScoreEntry>> _leaderboard = sl<ScoresRepository>().leaderboard(widget.gameId, limit: 10);
  bool _matching = false;

  Future<void> _playOnline(GameDefinition game, {bool private = false}) async {
    final spec = EngineRegistry.of(game.engine);
    if (spec.online == OnlineKind.quizRoom) {
      await context.push('/quiz/${quizRoomFor(game, suffix: private ? _randomCode() : null)}?game=${game.id}');
      return;
    }
    if (private) {
      await context.push('/room/${game.id}-${_randomCode()}?game=${game.id}');
      return;
    }
    setState(() => _matching = true);
    try {
      final roomId = await sl<RoomRepository>().quickMatch(game.id);
      if (mounted) await context.push('/room/$roomId?game=${game.id}');
    } on Failure catch (f) {
      if (mounted) showSnack(context, f.message, error: true);
    } finally {
      if (mounted) setState(() => _matching = false);
    }
  }

  Future<void> _joinWithCode(GameDefinition game) async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rejoindre une salle'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Code de la salle'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Rejoindre')),
        ],
      ),
    );
    controller.dispose();
    if (code == null || code.isEmpty || !mounted) return;
    final spec = EngineRegistry.of(game.engine);
    final room = code.contains('-') ? code : (spec.online == OnlineKind.quizRoom ? quizRoomFor(game, suffix: code) : '${game.id}-$code');
    await context.push(spec.online == OnlineKind.quizRoom ? '/quiz/$room?game=${game.id}' : '/room/$room?game=${game.id}');
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogCubit, CatalogState>(
      builder: (context, state) {
        final catalog = state.catalog;
        final game = catalog?.byId(widget.gameId);
        if (catalog == null) return Scaffold(appBar: AppBar(), body: const SkeletonList());
        if (game == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyView(icon: Icons.search_off_rounded, title: 'Jeu introuvable', message: 'Ce défi n\'existe pas ou a été retiré.'),
          );
        }
        final spec = EngineRegistry.of(game.engine);
        final visual = EngineVisuals.of(game.engine);
        final category = catalog.category(game.categoryId);
        final canBroadcast = context.select((AuthBloc b) => b.state.user?.role.canBroadcast ?? false);
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              DetailHeader(
                leading: EngineGlyph(engine: game.engine, size: 64),
                overline: [if (category != null) categoryNumber(category.id), visual.family.label].join('  ·  '),
                title: game.title,
                subtitle: category?.name,
                tags: [
                  Tag(spec.name, color: visual.color),
                  if (spec.modes.contains(PlayMode.online)) const Tag('En ligne', color: AppColors.sky, icon: Icons.public_rounded),
                ],
              ),
              const SizedBox(height: 20),
              FutureBuilder<List<GameScoreEntry>>(
                future: _leaderboard,
                builder: (context, snap) {
                  final entries = snap.data ?? const <GameScoreEntry>[];
                  return MetricStrip(
                    metrics: [
                      Metric('${spec.modes.length}', 'Modes', icon: Icons.layers_outlined),
                      Metric(entries.isEmpty ? '—' : compactNumber(entries.first.score), 'Record', color: entries.isEmpty ? null : AppColors.volt),
                      Metric(entries.isEmpty ? '—' : '${entries.length}${entries.length >= 10 ? '+' : ''}', 'Classés'),
                      Metric(category == null ? '—' : categoryNumber(category.id), 'Collection'),
                    ],
                  );
                },
              ),
              if (EngineRules.of(game.engine).isNotEmpty) ...[
                const SizedBox(height: 22),
                const Text('COMMENT JOUER', style: AppType.overline),
                const SizedBox(height: 8),
                Text(EngineRules.of(game.engine), style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.textMuted, height: 1.55)),
              ],
              const SizedBox(height: 24),
              if (spec.isFeature)
                _FeatureLink(route: game.cfgStr('route') ?? '/home')
              else ...[
                for (final mode in spec.modes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ModeRow(
                      mode: mode,
                      primary: mode == spec.modes.first,
                      busy: mode == PlayMode.online && _matching,
                      enabled: mode != PlayMode.live || canBroadcast,
                      onTap: () => switch (mode) {
                        PlayMode.solo => context.push('/play/${game.id}'),
                        PlayMode.local => context.push('/play/${game.id}/local'),
                        PlayMode.online => _playOnline(game),
                        PlayMode.live => context.push('/live/go?title=${Uri.encodeComponent(game.title)}&game=${game.id}'),
                      },
                    ),
                  ),
                if (spec.modes.contains(PlayMode.online)) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton.secondary(
                          label: 'Salle privée',
                          icon: Icons.lock_outline_rounded,
                          compact: true,
                          onPressed: () => _playOnline(game, private: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AppButton.secondary(label: 'J\'ai un code', icon: Icons.key_rounded, compact: true, onPressed: () => _joinWithCode(game)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 28),
                GroupedSection(
                  title: 'Fiche du jeu',
                  children: [
                    PropertyRow(label: 'Type de jeu', value: spec.name, icon: visual.icon),
                    PropertyRow(label: 'Famille', value: visual.family.label, icon: Icons.category_outlined, valueColor: visual.color),
                    if (category != null)
                      PropertyRow(
                        label: 'Collection',
                        value: category.name,
                        icon: Icons.folder_outlined,
                        onTap: () => context.push('/categories/${category.id}'),
                      ),
                    PropertyRow(label: 'Modes', value: spec.modes.map((m) => m.label.split(',').first).join(' · '), icon: Icons.layers_outlined),
                    const PropertyRow(label: 'Récompenses', value: 'XP et coins à chaque partie', icon: Icons.bolt_rounded),
                  ],
                ),
                const SectionHeader(title: 'Meilleurs scores', overline: 'Classement du jeu', padding: EdgeInsets.fromLTRB(0, 32, 0, 12)),
                FutureBuilder<List<GameScoreEntry>>(
                  future: _leaderboard,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const SizedBox(height: 220, child: SkeletonList(count: 3, padding: EdgeInsets.zero));
                    }
                    if (snap.hasError) {
                      return AppCard(
                        child: Row(
                          children: [
                            const IconTile(icon: Icons.cloud_off_rounded),
                            const SizedBox(width: 12),
                            Expanded(child: Text('Classement indisponible pour le moment.', style: theme.textTheme.bodySmall)),
                          ],
                        ),
                      );
                    }
                    final entries = snap.data ?? const [];
                    if (entries.isEmpty) {
                      return AppCard(
                        child: Row(
                          children: [
                            const IconTile(icon: Icons.emoji_events_outlined, color: AppColors.gold),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('Personne n\'a encore de score ici. Joue la première partie et prends la tête.', style: theme.textTheme.bodySmall),
                            ),
                          ],
                        ),
                      );
                    }
                    final me = context.read<AuthBloc>().state.user?.username;
                    return AppDataTable<GameScoreEntry>(
                      rows: entries,
                      onRowTap: (e) => context.push('/users/${e.username}'),
                      highlight: (e) => e.username == me,
                      columns: [
                        TableColumn(
                          label: '#',
                          width: 34,
                          cell: (_, e) => RankBadge(rank: e.rank, size: 24),
                        ),
                        TableColumn(
                          label: 'Joueur',
                          flex: 5,
                          cell: (_, e) => PersonCell(name: e.username, avatar: e.avatar, caption: 'Niveau ${e.level}', highlighted: e.username == me),
                        ),
                        TableColumn.text(label: 'Score', value: (e) => groupedNumber(e.score), numeric: true, flex: 3),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({required this.mode, required this.onTap, this.busy = false, this.enabled = true, this.primary = false});

  final PlayMode mode;
  final VoidCallback onTap;
  final bool busy;
  final bool enabled;
  final bool primary;

  String get _subtitle => switch (mode) {
    PlayMode.solo => 'Entraîne-toi et gagne de l\'XP et des coins',
    PlayMode.local => 'Passez-vous le téléphone, jusqu\'à 10 joueurs',
    PlayMode.online => 'Match rapide contre des joueurs connectés',
    PlayMode.live => enabled ? 'Joue avec ton audience pendant un live' : 'Réservé aux streamers et créateurs',
  };

  @override
  Widget build(BuildContext context) {
    final color = primary ? AppColors.volt : (mode == PlayMode.live ? AppColors.ember : AppColors.textMuted);
    return AppCard(
      onTap: enabled && !busy ? onTap : null,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: primary ? AppColors.volt : AppColors.line,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Row(
          children: [
            IconTile(icon: mode.icon, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mode.label, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(_subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            if (busy)
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            else
              Icon(Icons.play_arrow_rounded, color: primary ? AppColors.volt : AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _FeatureLink extends StatelessWidget {
  const _FeatureLink({required this.route});

  final String route;

  static const _labels = {
    '/leaderboard': (Icons.leaderboard_rounded, 'Classements', 'Grimpe au classement mondial et dans chaque jeu.'),
    '/marketplace': (Icons.storefront_rounded, 'Boutique', 'Objets et badges à débloquer avec tes coins.'),
    '/creator': (Icons.construction_rounded, 'Creator Studio', 'Crée ton propre défi et sa cagnotte.'),
    '/tournaments': (Icons.emoji_events_rounded, 'Tournois', 'Inscris-toi aux compétitions et aux finales.'),
    '/quests': (Icons.flag_rounded, 'Quêtes et progression', 'Missions du jour, bonus quotidien et série.'),
    '/live': (Icons.sensors_rounded, 'Lives', 'Regarde, réagis, envoie des cadeaux et joue en direct.'),
    '/social': (Icons.forum_rounded, 'Communauté', 'Partage tes exploits et défie tes amis.'),
    '/profile': (Icons.person_rounded, 'Profil', 'Ton avatar, tes statistiques et ta progression.'),
    '/games': (Icons.sports_esports_rounded, 'Catalogue', 'Des jeux recommandés pour toi.'),
    '/settings': (Icons.tune_rounded, 'Paramètres', 'Personnalise ton expérience.'),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, title, text) = _labels[route] ?? (Icons.north_east_rounded, 'Ouvrir', 'Fonctionnalité de la plateforme.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ce défi est une fonctionnalité de la plateforme : il se vit dans l\'écran « $title ».',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
        ),
        const SizedBox(height: 14),
        NavRow(
          icon: icon,
          title: title,
          subtitle: text,
          color: AppColors.volt,
          // Tab destinations are switched to; other screens are pushed on top.
          onTap: () => const {'/home', '/games', '/live', '/social', '/profile'}.contains(route) ? context.go(route) : context.push(route),
        ),
      ],
    );
  }
}
