import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../data/live_repository.dart';
import '../live_list_cubit.dart';

/// Icon for a live category (chosen by the streamer in "Lancer un live").
IconData liveCategoryIcon(String category) => switch (category.toLowerCase()) {
  'quiz' => Icons.quiz_rounded,
  'défis' || 'defis' => Icons.bolt_rounded,
  'musique' => Icons.music_note_rounded,
  'talk' => Icons.mic_rounded,
  'sport' => Icons.sports_soccer_rounded,
  'manga' => Icons.auto_stories_rounded,
  'création' || 'creation' => Icons.brush_rounded,
  _ => Icons.sports_esports_rounded,
};

String liveDuration(DateTime? startedAt) {
  if (startedAt == null) return '';
  final d = DateTime.now().difference(startedAt);
  if (d.inMinutes < 1) return 'à l\'instant';
  if (d.inHours < 1) return '${d.inMinutes} min';
  return '${d.inHours} h ${(d.inMinutes % 60).toString().padLeft(2, '0')}';
}

/// "Live" tab: who is streaming right now.
class LivePage extends StatelessWidget {
  const LivePage({super.key});

  @override
  Widget build(BuildContext context) {
    final canBroadcast = context.select((AuthBloc b) => b.state.user?.role.canBroadcast ?? false);
    return BlocProvider(
      create: (_) => LiveListCubit(sl())..start(),
      child: Scaffold(
        appBar: AppBar(title: const Text('En direct')),
        floatingActionButton: canBroadcast
            ? FloatingActionButton.extended(
                onPressed: () => context.push('/live/go'),
                icon: const Icon(Icons.sensors_rounded),
                label: const Text('Lancer un live'),
                backgroundColor: AppColors.ember,
                foregroundColor: Colors.white,
              )
            : null,
        body: BlocBuilder<LiveListCubit, LiveListState>(
          builder: (context, state) {
            final cubit = context.read<LiveListCubit>();
            if (state.loading) return const SkeletonGrid(tileHeight: 200);
            if (state.lives.isEmpty && state.error != null) return ErrorView(message: state.error!, onRetry: cubit.refresh);
            return RefreshIndicator(
              onRefresh: cubit.refresh,
              child: state.lives.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 64),
                        EmptyView(
                          icon: Icons.sensors_off_rounded,
                          title: 'Aucun live en cours',
                          message: canBroadcast
                              ? 'Lance le tien : quiz, défis, sondages avec ton audience.'
                              : 'Les lives apparaissent ici dès qu\'un streamer démarre.',
                          action: canBroadcast
                              ? AppButton(label: 'Lancer un live', icon: Icons.sensors_rounded, expand: false, onPressed: () => context.push('/live/go'))
                              : null,
                        ),
                      ],
                    )
                  : CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                            child: Row(
                              children: [
                                const LiveTag(),
                                const SizedBox(width: 10),
                                Text(
                                  '${state.lives.length} live${state.lives.length > 1 ? 's' : ''} · '
                                  '${compactNumber(state.lives.fold<int>(0, (n, l) => n + l.viewers))} spectateurs',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                          sliver: SliverGrid.builder(
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 380,
                              mainAxisExtent: 196,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                            ),
                            itemCount: state.lives.length,
                            itemBuilder: (context, i) => LiveCard(live: state.lives[i]),
                          ),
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

/// A live in a grid or carousel: a "screen" area tinted with the host's
/// colour, then title, host and category.
class LiveCard extends StatelessWidget {
  const LiveCard({super.key, required this.live, this.width});

  final LiveSession live;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.forSeed(live.host);
    final theme = Theme.of(context).textTheme;
    return SizedBox(
      width: width,
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: () => context.push('/live/${live.room}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                color: AppColors.tint(color, 0.16),
                padding: const EdgeInsets.all(10),
                child: Stack(
                  children: [
                    Center(child: Icon(liveCategoryIcon(live.category), size: 40, color: color.withValues(alpha: 0.7))),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Tag('Live', color: AppColors.ember, filled: true),
                        const SizedBox(width: 6),
                        _Overlay(icon: Icons.visibility_outlined, text: compactNumber(live.viewers)),
                        const Spacer(),
                        if (live.quizRoomId != null) const Tag('Quiz', color: AppColors.lilac, filled: true),
                      ],
                    ),
                    if (live.startedAt != null)
                      Align(
                        alignment: Alignment.bottomRight,
                        child: _Overlay(text: liveDuration(live.startedAt)),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(
                children: [
                  UserAvatar(name: live.host, avatar: live.hostAvatar, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(live.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.titleSmall),
                        Text('${live.host} · ${live.category}', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Overlay extends StatelessWidget {
  const _Overlay({required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: AppColors.ink.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(AppSpace.radiusSm)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 13, color: AppColors.text), const SizedBox(width: 4)],
        Text(text, style: AppType.number(11.5, weight: FontWeight.w600)),
      ],
    ),
  );
}
