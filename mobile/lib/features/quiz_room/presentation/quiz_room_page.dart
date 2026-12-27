import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/countdown_bar.dart';
import '../../../core/widgets/data_views.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../../games/engines/common/engine_widgets.dart';
import '../../multiplayer/domain/lockstep.dart';
import 'quiz_room_bloc.dart';
import '../../../core/services/haptics.dart';

class QuizRoomPage extends StatelessWidget {
  const QuizRoomPage({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => QuizRoomBloc(realtime: sl(), roomId: roomId),
      child: Scaffold(
        appBar: AppBar(
          title: BlocSelector<QuizRoomBloc, QuizRoomState, String>(
            selector: (s) => s.title,
            builder: (_, t) => Text(t, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        body: const SafeArea(top: false, child: QuizRoomView()),
      ),
    );
  }
}

/// Quiz room UI bound to the nearest [QuizRoomBloc] (full page or live overlay).
class QuizRoomView extends StatelessWidget {
  const QuizRoomView({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final me = context.select((AuthBloc b) => b.state.user?.username) ?? '';
    return BlocConsumer<QuizRoomBloc, QuizRoomState>(
      listenWhen: (a, b) => a.phase != QuizPhase.finished && b.phase == QuizPhase.finished,
      listener: (context, _) => context.read<AuthBloc>().add(const AuthProfileRefreshed()),
      builder: (context, s) => switch (s.phase) {
        QuizPhase.connecting => const LoadingView(message: 'Connexion au quiz…'),
        QuizPhase.lobby => _Lobby(state: s, me: me),
        QuizPhase.question || QuizPhase.reveal => _Question(state: s, me: me, compact: compact),
        QuizPhase.finished => _Podium(state: s, me: me, compact: compact),
      },
    );
  }
}

class _Lobby extends StatelessWidget {
  const _Lobby({required this.state, required this.me});

  final QuizRoomState state;
  final String me;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        DetailHeader(
          leading: const IconTile(icon: Icons.quiz_rounded, color: AppColors.lilac, size: 56),
          overline: 'Salle de quiz',
          title: state.title,
          subtitle: '${state.totalQuestions} questions · bonus de vitesse',
        ),
        const SizedBox(height: 20),
        MetricStrip(
          metrics: [
            Metric('${state.players.length}', 'Joueurs'),
            Metric('${state.totalQuestions}', 'Questions'),
            const Metric('×2', 'Vitesse', caption: 'max. par réponse'),
          ],
        ),
        const SizedBox(height: 22),
        GroupedSection(
          title: 'Dans la salle',
          children: [
            for (final p in state.players)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    UserAvatar(name: p, size: 32),
                    const SizedBox(width: 12),
                    Expanded(child: Text(p == me ? '$p (toi)' : p, style: Theme.of(context).textTheme.titleSmall)),
                    if (p == state.host) const Tag('Hôte', color: AppColors.gold, icon: Icons.star_rounded),
                  ],
                ),
              ),
            if (state.players.isEmpty) const PropertyRow(label: 'En attente de joueurs…'),
          ],
        ),
        const SizedBox(height: 24),
        AppButton(
          label: 'Lancer le quiz',
          icon: Icons.play_arrow_rounded,
          onPressed: state.players.contains(me) ? () => context.read<QuizRoomBloc>().add(const QuizStartPressed()) : null,
        ),
        const SizedBox(height: 10),
        Text(
          'Tout le monde répond en même temps. Plus tu réponds vite, plus tu marques.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _Question extends StatelessWidget {
  const _Question({required this.state, required this.me, required this.compact});

  final QuizRoomState state;
  final String me;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final q = state.question;
    if (q == null) return const LoadingView();
    final bloc = context.read<QuizRoomBloc>();
    final revealed = state.phase == QuizPhase.reveal;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Text('QUESTION ${q.index + 1}/${q.total}', style: AppType.overline),
            const Spacer(),
            Text('${state.scores[me] ?? 0}', style: AppType.number(18, color: AppColors.volt)),
            Text(' pts', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 8),
        CountdownBar(
          key: ValueKey(q.id),
          duration: Duration(seconds: q.timeLimit),
          remaining: bloc.clock.until(state.endsAt),
          paused: revealed,
        ),
        const SizedBox(height: 14),
        PromptCard(text: q.text, fontSize: compact ? 17 : 20),
        const SizedBox(height: 14),
        for (var i = 0; i < q.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnswerButton(
              leading: 'ABCD'[i],
              label: q.options[i],
              onTap: () {
                Haptics.selectionClick();
                bloc.add(QuizAnswered(i));
              },
              state: revealed
                  ? (i == state.correctIndex ? AnswerState.correct : (i == state.myAnswer ? AnswerState.wrong : AnswerState.disabled))
                  : (state.myAnswer == null ? AnswerState.idle : (state.myAnswer == i ? AnswerState.selected : AnswerState.disabled)),
            ),
          ),
        if (state.lastCorrect != null)
          Center(
            child: FeedbackBanner(text: state.lastCorrect! ? '+${state.lastPoints} points' : 'Mauvaise réponse', positive: state.lastCorrect!),
          ),
        if (revealed && !compact) ...[const SizedBox(height: 20), _Scoreboard(scores: state.scores, me: me, limit: 5)],
      ],
    );
  }
}

/// Live ranking of the room, as a table.
class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.scores, required this.me, this.limit});

  final Map<String, int> scores;
  final String me;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final ranked = ranking(scores);
    final rows = limit == null ? ranked : ranked.take(limit!).toList();
    return AppDataTable<MapEntry<String, int>>(
      rows: rows,
      rowHeight: 50,
      highlight: (e) => e.key == me,
      emptyLabel: 'Aucun point marqué',
      columns: [
        TableColumn(
          label: '#',
          width: 34,
          cell: (_, e) => RankBadge(rank: ranked.indexOf(e) + 1, size: 24),
        ),
        TableColumn(
          label: 'Joueur',
          flex: 5,
          cell: (_, e) => PersonCell(name: e.key, highlighted: e.key == me),
        ),
        TableColumn.text(label: 'Points', value: (e) => groupedNumber(e.value), numeric: true, flex: 2),
      ],
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.state, required this.me, required this.compact});

  final QuizRoomState state;
  final String me;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ranked = ranking(state.scores);
    final myRank = ranked.indexWhere((e) => e.key == me);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const Text('QUIZ TERMINÉ', style: AppType.overline),
        const SizedBox(height: 6),
        Text(
          myRank == 0 ? 'Victoire' : (myRank > 0 ? 'Tu finis ${myRank + 1}e' : 'Résultats'),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: myRank == 0 ? AppColors.volt : null),
        ),
        if (myRank >= 0) ...[
          const SizedBox(height: 4),
          Text('${ranked[myRank].value} points sur ${ranked.length} joueurs', style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 20),
        _Scoreboard(scores: state.scores, me: me),
        if (!compact) ...[
          const SizedBox(height: 16),
          Text('XP et coins ajoutés à ton profil.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          AppButton.secondary(label: 'Quitter', onPressed: () => context.pop()),
        ],
      ],
    );
  }
}
