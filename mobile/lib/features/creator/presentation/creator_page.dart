import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di.dart';
import '../../../core/presentation/load_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../data/challenge_repository.dart';
import 'creator_cubit.dart';

/// Quiz topics available to creators (keys match the server's question bank).
const creatorTopics = <String, (String, IconData)>{
  'culture': ('Culture G', Icons.public_rounded),
  'football': ('Football', Icons.sports_soccer_rounded),
  'manga': ('Manga', Icons.auto_stories_rounded),
  'afrique': ('Afrique', Icons.terrain_rounded),
  'drapeaux': ('Drapeaux', Icons.flag_rounded),
  'geo': ('Géographie', Icons.map_rounded),
  'musique': ('Musique', Icons.music_note_rounded),
  'gaming': ('Gaming', Icons.sports_esports_rounded),
  'science': ('Science', Icons.science_rounded),
  'histoire': ('Histoire', Icons.history_edu_rounded),
  'langue': ('Langues', Icons.translate_rounded),
  'logique': ('Logique', Icons.extension_rounded),
  'math': ('Calcul', Icons.calculate_rounded),
};

const _maxQuestions = 20;

class CreatorPage extends StatelessWidget {
  const CreatorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Studio créateur'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Créer'),
              Tab(text: 'Publiés'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            BlocProvider(create: (_) => CreatorCubit(sl())..init(), child: const _CreateTab()),
            BlocProvider(create: (_) => LoadCubit<List<ChallengeSummary>>(sl<ChallengeRepository>().publicChallenges)..load(), child: const _ChallengesTab()),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.title, {this.trailing});

  final int number;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Row(
      children: [
        Text(number.toString().padLeft(2, '0'), style: AppType.number(13, color: AppColors.volt)),
        const SizedBox(width: 10),
        Expanded(child: Text(title.toUpperCase(), style: AppType.overline)),
        ?trailing,
      ],
    ),
  );
}

class _CreateTab extends StatelessWidget {
  const _CreateTab();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CreatorCubit, CreatorState>(
      listenWhen: (a, b) => (b.error != null && a.error != b.error) || (a.created == null && b.created != null),
      listener: (context, s) {
        if (s.error != null) showSnack(context, s.error!, error: true);
        if (s.created != null) {
          context.read<AuthBloc>().add(const AuthProfileRefreshed());
          showSnack(context, 'Challenge publié', success: true);
        }
      },
      builder: (context, s) {
        final cubit = context.read<CreatorCubit>();
        final created = s.created;
        if (created != null) {
          return StateMessage(
            icon: Icons.rocket_launch_rounded,
            color: AppColors.volt,
            title: '« ${created.title} » est en ligne',
            message: '${created.questionCount} questions prêtes. Partage le code de la salle et lance la partie.',
            action: AppButton(
              label: 'Ouvrir la salle',
              icon: Icons.play_arrow_rounded,
              expand: false,
              onPressed: () => context.push('/quiz/${created.roomId}'),
            ),
          );
        }
        final coins = context.select((AuthBloc b) => b.state.user?.coins ?? 0);
        final maxPrize = coins.clamp(0, 5000);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const _Step(1, 'Titre'),
            TextField(
              onChanged: cubit.setTitle,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Ex. Le grand quiz foot africain'),
            ),
            const _Step(2, 'Thème'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in creatorTopics.entries)
                  ChoiceChip(
                    avatar: Icon(e.value.$2, size: 16, color: s.topic == e.key ? AppColors.onVolt : AppColors.textMuted),
                    label: Text(e.value.$1),
                    selected: s.topic == e.key,
                    showCheckmark: false,
                    onSelected: (_) => cubit.setTopic(e.key),
                  ),
              ],
            ),
            const _Step(3, 'Règles'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('Cagnotte', style: Theme.of(context).textTheme.titleSmall)),
                      const CoinGlyph(size: 14),
                      const SizedBox(width: 6),
                      Text(groupedNumber(s.prizePool), style: AppType.number(16, color: AppColors.gold)),
                    ],
                  ),
                  Slider(
                    value: s.prizePool.clamp(0, maxPrize).toDouble(),
                    max: maxPrize == 0 ? 1 : maxPrize.toDouble(),
                    divisions: 50,
                    onChanged: maxPrize == 0 ? null : (v) => cubit.setPrize(v.round()),
                  ),
                  Text(
                    maxPrize == 0 ? 'Gagne des coins en jouant pour offrir une cagnotte.' : 'Prélevée sur ton solde et versée au vainqueur.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Divider(height: 28),
                  Row(
                    children: [
                      Expanded(child: Text('Joueurs maximum', style: Theme.of(context).textTheme.titleSmall)),
                      Text('${s.maxPlayers}', style: AppType.number(16)),
                    ],
                  ),
                  Slider(value: s.maxPlayers.toDouble(), min: 2, max: 200, divisions: 99, onChanged: (v) => cubit.setMaxPlayers(v.round())),
                ],
              ),
            ),
            _Step(
              4,
              'Questions  ${s.questions.length}/$_maxQuestions',
              trailing: Tag(s.aiEnabled ? 'Génération IA' : 'Banque FR', color: s.aiEnabled ? AppColors.success : AppColors.sky),
            ),
            Row(
              children: [
                Expanded(
                  child: AppButton.secondary(
                    label: 'Générer 5',
                    icon: Icons.auto_awesome_rounded,
                    compact: true,
                    loading: s.generating,
                    onPressed: s.questions.length >= _maxQuestions ? null : () => cubit.generate(5),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton.secondary(
                    label: 'Écrire',
                    icon: Icons.edit_rounded,
                    compact: true,
                    onPressed: s.questions.length >= _maxQuestions ? null : () => _editQuestion(context, null, null),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (s.questions.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.line),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Aucune question pour l\'instant. Génère-en à partir du thème ou écris les tiennes.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            for (var i = 0; i < s.questions.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                  onTap: () => _editQuestion(context, s.questions[i], i),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 26,
                        child: Text('${i + 1}', style: AppType.number(14, color: AppColors.textFaint)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.questions[i].question, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(Icons.check_rounded, size: 14, color: AppColors.success),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    s.questions[i].options[s.questions[i].answer],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Retirer',
                        icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textFaint),
                        onPressed: () => cubit.removeQuestion(i),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            AppButton(label: 'Publier le challenge', icon: Icons.rocket_launch_rounded, loading: s.publishing, onPressed: s.canPublish ? cubit.publish : null),
            if (!s.canPublish && !s.publishing)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Il faut un titre (3 caractères min.) et au moins une question.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _editQuestion(BuildContext context, ChallengeQuestion? existing, int? index) async {
    final cubit = context.read<CreatorCubit>();
    final q = TextEditingController(text: existing?.question);
    final opts = List.generate(4, (i) => TextEditingController(text: existing != null && i < existing.options.length ? existing.options[i] : ''));
    var answer = existing?.answer ?? 0;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(existing == null ? 'Nouvelle question' : 'Modifier la question', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 14),
                TextField(
                  controller: q,
                  maxLength: 300,
                  maxLines: 3,
                  minLines: 1,
                  decoration: const InputDecoration(labelText: 'Question'),
                ),
                Text('Touche le cercle pour marquer la bonne réponse.', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                for (var i = 0; i < 4; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: opts[i],
                      decoration: InputDecoration(
                        labelText: 'Réponse ${'ABCD'[i]}${i < 2 ? '' : ' (optionnelle)'}',
                        suffixIcon: IconButton(
                          tooltip: 'Bonne réponse',
                          icon: Icon(
                            answer == i ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            color: answer == i ? AppColors.success : AppColors.textFaint,
                          ),
                          onPressed: () => setState(() => answer = i),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                AppButton(label: 'Valider', onPressed: () => Navigator.pop(context, true)),
              ],
            ),
          ),
        ),
      ),
    );
    final options = [for (final o in opts) o.text.trim()];
    final filled = options.where((o) => o.isNotEmpty).toList();
    if (ok == true && q.text.trim().isNotEmpty && filled.length >= 2 && options[answer].isNotEmpty) {
      cubit.upsertQuestion(ChallengeQuestion(question: q.text.trim(), options: filled, answer: filled.indexOf(options[answer])), index);
    } else if (ok == true && context.mounted) {
      showSnack(context, 'Il faut une question, au moins 2 réponses et une bonne réponse remplie.', error: true);
    }
    q.dispose();
    for (final o in opts) {
      o.dispose();
    }
  }
}

class _ChallengesTab extends StatelessWidget {
  const _ChallengesTab();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadCubit<List<ChallengeSummary>>, LoadState<List<ChallengeSummary>>>(
      builder: (context, s) {
        final list = s.data;
        final cubit = context.read<LoadCubit<List<ChallengeSummary>>>();
        if (list == null) {
          return s.loading ? const SkeletonList(count: 5, itemHeight: 76) : ErrorView(message: s.error ?? 'Erreur', onRetry: cubit.load);
        }
        if (list.isEmpty) {
          return const EmptyView(icon: Icons.construction_rounded, title: 'Aucun challenge publié', message: 'Crée le premier depuis l\'onglet « Créer ».');
        }
        return RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final c = list[i];
              final topic = creatorTopics[c.topic];
              return AppCard(
                onTap: () => context.push('/quiz/${c.roomId}'),
                child: Row(
                  children: [
                    IconTile(icon: topic?.$2 ?? Icons.quiz_rounded, color: AppColors.forSeed(c.topic)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 2),
                          Text('par ${c.creator} · ${c.questionCount} questions · ${c.playersInRoom} en salle', style: Theme.of(context).textTheme.bodySmall),
                          if (c.prizeWinner != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text('Remporté par ${c.prizeWinner}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.gold)),
                            ),
                        ],
                      ),
                    ),
                    if (c.prizePool > 0) ...[
                      const SizedBox(width: 8),
                      const CoinGlyph(size: 14),
                      const SizedBox(width: 4),
                      Text(compactNumber(c.prizePool), style: AppType.number(14, color: AppColors.gold)),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
