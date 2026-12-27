import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di.dart';
import '../../../../core/realtime/realtime_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/data_views.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../catalog/domain/catalog.dart';
import '../../../catalog/presentation/catalog_cubit.dart';
import '../../../chat/chat_cubit.dart';
import '../../../chat/chat_panel.dart';
import '../../../games/data/content_repository.dart';
import '../../../games/domain/content.dart';
import '../../../games/engine/engine_registry.dart';
import '../../data/room_channel.dart';
import '../../domain/lockstep.dart';
import 'room_bloc.dart';

/// Online lobby + match for lockstep and race games.
class OnlineRoomPage extends StatefulWidget {
  const OnlineRoomPage({super.key, required this.roomId, required this.gameId});

  final String roomId;
  final String gameId;

  @override
  State<OnlineRoomPage> createState() => _OnlineRoomPageState();
}

class _OnlineRoomPageState extends State<OnlineRoomPage> {
  late final Future<GameContent> _content = sl<ContentRepository>().load();

  @override
  Widget build(BuildContext context) {
    final game = context.select((CatalogCubit c) => c.state.catalog?.byId(widget.gameId));
    final me = context.select((AuthBloc b) => b.state.user?.username) ?? '';
    if (game == null) return Scaffold(appBar: AppBar(), body: const LoadingView());
    return FutureBuilder<GameContent>(
      future: _content,
      builder: (context, snap) {
        if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const LoadingView());
        final rules = EngineRegistry.onlineGame(game, snap.data!);
        if (rules == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyView(
              icon: Icons.cloud_off_rounded,
              title: 'Pas de mode en ligne',
              message: 'Ce jeu se joue en solo ou entre amis sur un téléphone.',
            ),
          );
        }
        return MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) => RoomBloc(channel: RoomChannel(sl<RealtimeClient>(), widget.roomId), game: rules, me: me, gameId: game.id),
            ),
            BlocProvider(
              create: (_) => ChatCubit(realtime: sl(), room: 'room-${widget.roomId}'),
            ),
          ],
          child: _RoomScaffold(game: game, rules: rules, me: me),
        );
      },
    );
  }
}

class _RoomScaffold extends StatelessWidget {
  const _RoomScaffold({required this.game, required this.rules, required this.me});

  final GameDefinition game;
  final LockstepGame<dynamic> rules;
  final String me;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RoomBloc, RoomState>(
      listenWhen: (a, b) => (b.error != null && a.error != b.error) || (b.winner != null && a.winner != b.winner),
      listener: (context, s) {
        if (s.error != null) showSnack(context, s.error!, error: true);
        // Rewards were granted by the server when the match ended.
        if (s.phase == RoomPhase.finished && s.winner != null) context.read<AuthBloc>().add(const AuthProfileRefreshed());
      },
      builder: (context, s) {
        final bloc = context.read<RoomBloc>();
        return Scaffold(
          appBar: AppBar(
            title: Text(game.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              if (s.phase == RoomPhase.lobby || s.phase == RoomPhase.finished)
                IconButton(
                  tooltip: 'Chat',
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => BlocProvider.value(
                      value: context.read<ChatCubit>(),
                      child: SizedBox(height: MediaQuery.sizeOf(context).height * 0.6, child: const ChatPanel()),
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              if (!s.connected)
                Container(
                  width: double.infinity,
                  color: AppColors.tint(AppColors.warning, 0.16),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.warning)),
                      SizedBox(width: 10),
                      Text(
                        'Reconnexion en cours…',
                        style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: switch (s.phase) {
                  RoomPhase.joining => const LoadingView(message: 'Connexion à la salle…'),
                  RoomPhase.error => ErrorView(message: s.error ?? 'Impossible de rejoindre', onRetry: () => context.pop()),
                  RoomPhase.lobby => _Lobby(state: s, rules: rules, me: me, isHost: bloc.isHost),
                  RoomPhase.playing => rules.render(
                    context,
                    state: s.gameState,
                    me: me,
                    players: s.room?.players ?? const [],
                    spectator: !bloc.isPlayer,
                    send: bloc.send,
                  ),
                  RoomPhase.finished => _Finished(state: s, me: me, isHost: bloc.isHost, rules: rules),
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Lobby extends StatelessWidget {
  const _Lobby({required this.state, required this.rules, required this.me, required this.isHost});

  final RoomState state;
  final LockstepGame<dynamic> rules;
  final String me;
  final bool isHost;

  @override
  Widget build(BuildContext context) {
    final room = state.room!;
    final enough = room.members.length >= rules.minPlayers;
    final code = room.id.substring(room.id.lastIndexOf('-') + 1);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        AppCard(
          accent: AppColors.volt,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('CODE DE LA SALLE', style: AppType.overline),
                    const SizedBox(height: 6),
                    Text(code.toUpperCase(), style: AppType.number(32, color: AppColors.volt).copyWith(letterSpacing: 4)),
                  ],
                ),
              ),
              AppButton.secondary(
                label: 'Copier',
                icon: Icons.copy_rounded,
                compact: true,
                expand: false,
                onPressed: () {
                  unawaited(Clipboard.setData(ClipboardData(text: room.id)));
                  showSnack(context, 'Code copié : envoie-le à tes amis', success: true);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        GroupedSection(
          title: 'Joueurs  ${room.members.length}/${room.maxPlayers}',
          footer: 'Minimum ${rules.minPlayers} joueurs. La salle se remplit aussi via « Match rapide ».',
          children: [
            for (final (i, p) in room.members.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 4,
                      height: 28,
                      decoration: BoxDecoration(color: AppColors.players[i % AppColors.players.length], borderRadius: BorderRadius.circular(2)),
                    ),
                    const SizedBox(width: 10),
                    UserAvatar(name: p, size: 34),
                    const SizedBox(width: 12),
                    Expanded(child: Text(p == me ? '$p (toi)' : p, style: Theme.of(context).textTheme.titleSmall)),
                    if (p == room.host) const Tag('Hôte', color: AppColors.gold, icon: Icons.star_rounded),
                  ],
                ),
              ),
            for (var i = room.members.length; i < rules.minPlayers; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    const SizedBox(width: 14),
                    const SizedBox(width: 34, child: Icon(Icons.person_add_alt_rounded, color: AppColors.textFaint, size: 20)),
                    const SizedBox(width: 12),
                    Text('En attente d\'un joueur…', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (isHost)
          AppButton(
            label: enough ? 'Lancer la partie' : 'En attente de joueurs',
            icon: Icons.play_arrow_rounded,
            onPressed: enough ? () => context.read<RoomBloc>().add(const RoomStartPressed()) : null,
          )
        else
          AppCard(
            child: Row(
              children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 12),
                Expanded(child: Text('L\'hôte va lancer la partie…', style: Theme.of(context).textTheme.bodyMedium)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished({required this.state, required this.me, required this.isHost, required this.rules});

  final RoomState state;
  final String me;
  final bool isHost;
  final LockstepGame<dynamic> rules;

  @override
  Widget build(BuildContext context) {
    final ranked = ranking(state.scores);
    final winner = state.winner;
    final won = winner == me;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text('FIN DE PARTIE', style: AppType.overline),
        const SizedBox(height: 6),
        Text(
          winner == null || winner.isEmpty ? 'Partie terminée' : (won ? 'Tu as gagné' : '$winner gagne'),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: won ? AppColors.volt : null),
        ),
        const SizedBox(height: 4),
        Text('XP et coins crédités sur ton profil.', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 20),
        AppDataTable<MapEntry<String, int>>(
          rows: ranked,
          highlight: (e) => e.key == me,
          columns: [
            TableColumn(
              label: '#',
              width: 34,
              cell: (_, e) => RankBadge(rank: ranked.indexOf(e) + 1, size: 24),
            ),
            TableColumn(
              label: 'Joueur',
              flex: 5,
              cell: (_, e) => PersonCell(name: e.key, caption: e.key == me ? 'Toi' : null, highlighted: e.key == me),
            ),
            TableColumn.text(label: 'Points', value: (e) => groupedNumber(e.value), numeric: true, flex: 2),
          ],
        ),
        const SizedBox(height: 24),
        if (isHost)
          AppButton(label: 'Revanche', icon: Icons.replay_rounded, onPressed: () => context.read<RoomBloc>().add(const RoomStartPressed()))
        else
          Text('L\'hôte peut lancer une revanche.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 10),
        AppButton.secondary(label: 'Quitter la salle', onPressed: () => context.pop()),
      ],
    );
  }
}
