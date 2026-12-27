import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../catalog/presentation/catalog_cubit.dart';
import '../../../games/data/content_repository.dart';
import '../../../games/domain/content.dart';
import '../../../games/engine/engine_registry.dart';
import '../../domain/lockstep.dart';
import 'local_match_cubit.dart';
import 'local_match_view.dart';

/// Pass & play: friends share one device. Names first, then the match.
class LocalPartyPage extends StatefulWidget {
  const LocalPartyPage({super.key, required this.gameId});

  final String gameId;

  @override
  State<LocalPartyPage> createState() => _LocalPartyPageState();
}

class _LocalPartyPageState extends State<LocalPartyPage> {
  late final Future<GameContent> _content = sl<ContentRepository>().load();
  final List<TextEditingController> _names = [];
  List<String>? _players;
  int _round = 0;
  bool _finished = false;
  List<MapEntry<String, int>> _ranking = const [];

  @override
  void initState() {
    super.initState();
    final me = context.read<AuthBloc>().state.user?.username ?? 'Joueur 1';
    _names.addAll([TextEditingController(text: me), TextEditingController(text: 'Joueur 2')]);
  }

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  void _start() {
    final names = <String>[];
    for (final c in _names) {
      var n = c.text.trim();
      if (n.isEmpty) n = 'Joueur ${names.length + 1}';
      while (names.contains(n)) {
        n = '$n·';
      }
      names.add(n);
    }
    setState(() {
      _players = names;
      _finished = false;
      _round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = context.select((CatalogCubit c) => c.state.catalog?.byId(widget.gameId));
    return Scaffold(
      appBar: AppBar(title: Text(game?.title ?? 'Entre amis', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: game == null
          ? const LoadingView()
          : FutureBuilder<GameContent>(
              future: _content,
              builder: (context, snap) {
                if (!snap.hasData) return const LoadingView();
                final rules = EngineRegistry.of(game.engine).lockstep?.call(game, snap.data!);
                if (rules == null) {
                  return const EmptyView(
                    icon: Icons.phonelink_off_rounded,
                    title: 'Pas de mode « un seul téléphone »',
                    message: 'Ce jeu se joue en solo ou en ligne.',
                  );
                }
                final players = _players;
                if (players == null) return _setup(rules);
                if (_finished) return _results(rules);
                return BlocProvider(
                  key: ValueKey(_round),
                  create: (_) => LocalMatchCubit(game: rules, humans: players, seed: Random().nextInt(0x7FFFFFFF)),
                  child: BlocListener<LocalMatchCubit, LocalMatchState>(
                    listenWhen: (a, b) => !a.finished && b.finished,
                    listener: (context, s) => Future<void>.delayed(const Duration(milliseconds: 1500), () {
                      if (!mounted) return;
                      setState(() {
                        _finished = true;
                        _ranking = ranking(s.scores);
                      });
                    }),
                    child: LocalMatchView(me: players.first),
                  ),
                );
              },
            ),
    );
  }

  Widget _setup(LockstepGame<dynamic> rules) {
    final max = rules.maxPlayers.clamp(2, 10);
    final min = rules.minPlayers.clamp(2, max);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const Text('ENTRE AMIS · UN SEUL TÉLÉPHONE', style: AppType.overline),
        const SizedBox(height: 6),
        Text('Qui joue ?', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('De $min à $max joueurs. Passez-vous le téléphone à chaque tour.', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 20),
        for (var i = 0; i < _names.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: _names[i],
              maxLength: 16,
              decoration: InputDecoration(
                counterText: '',
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Container(
                    width: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.players[i % AppColors.players.length], borderRadius: BorderRadius.circular(6)),
                    child: Text('${i + 1}', style: AppType.number(14, color: AppColors.onVolt)),
                  ),
                ),
                suffixIcon: _names.length > min
                    ? IconButton(
                        tooltip: 'Retirer',
                        icon: const Icon(Icons.close_rounded, color: AppColors.textFaint),
                        onPressed: () => setState(() => _names.removeAt(i).dispose()),
                      )
                    : null,
              ),
            ),
          ),
        if (_names.length < max)
          AppButton.secondary(
            label: 'Ajouter un joueur',
            icon: Icons.person_add_alt_1_rounded,
            compact: true,
            onPressed: () => setState(() => _names.add(TextEditingController(text: 'Joueur ${_names.length + 1}'))),
          ),
        const SizedBox(height: 24),
        AppButton(label: 'Lancer la partie', icon: Icons.play_arrow_rounded, onPressed: _names.length >= min ? _start : null),
      ],
    );
  }

  Widget _results(LockstepGame<dynamic> rules) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text('FIN DE PARTIE', style: AppType.overline),
        const SizedBox(height: 6),
        if (_ranking.isNotEmpty) ...[
          Text('${_ranking.first.key} gagne', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          Text('${_ranking.first.value} points', style: AppType.number(18, color: AppColors.volt)),
        ],
        const SizedBox(height: 20),
        for (var i = 0; i < _ranking.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              accent: i == 0 ? AppColors.volt : null,
              child: Row(
                children: [
                  RankBadge(rank: i + 1),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_ranking[i].key, style: Theme.of(context).textTheme.titleSmall)),
                  Text('${_ranking[i].value}', style: AppType.number(17)),
                  Text(' pts', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        AppButton(label: 'Revanche', icon: Icons.replay_rounded, onPressed: _start),
        const SizedBox(height: 10),
        AppButton.secondary(label: 'Changer les joueurs', onPressed: () => setState(() => _players = null)),
        const SizedBox(height: 4),
        Center(
          child: AppButton.ghost(label: 'Quitter', onPressed: () => context.pop()),
        ),
      ],
    );
  }
}
