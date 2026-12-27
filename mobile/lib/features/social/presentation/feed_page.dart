import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/di.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../data/social_repository.dart';
import 'feed_cubit.dart';
import '../../../core/services/haptics.dart';

String timeAgo(DateTime? at) {
  if (at == null) return '';
  final d = DateTime.now().difference(at);
  if (d.inMinutes < 1) return 'à l\'instant';
  if (d.inHours < 1) return 'il y a ${d.inMinutes} min';
  if (d.inDays < 1) return 'il y a ${d.inHours} h';
  if (d.inDays < 7) return 'il y a ${d.inDays} j';
  return DateFormat('d MMM', 'fr').format(at);
}

class FeedPage extends StatelessWidget {
  const FeedPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => FeedCubit(sl())..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Communauté')),
        body: BlocConsumer<FeedCubit, FeedState>(
          listenWhen: (a, b) => b.error != null && a.error != b.error,
          listener: (context, s) => showSnack(context, s.error!, error: true),
          builder: (context, state) {
            final cubit = context.read<FeedCubit>();
            if (state.loading) return const SkeletonList(count: 5, itemHeight: 120);
            if (state.posts.isEmpty && state.error != null) return ErrorView(message: state.error!, onRetry: cubit.load);
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 32),
                itemCount: state.posts.isEmpty ? 2 : state.posts.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) return const _Composer();
                  if (state.posts.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 32),
                      child: EmptyView(
                        icon: Icons.forum_outlined,
                        title: 'Le fil est encore calme',
                        message: 'Publie le premier message : un score, un défi lancé à tes amis, un exploit.',
                      ),
                    );
                  }
                  return _PostCard(post: state.posts[i - 1]);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Composer extends StatefulWidget {
  const _Composer();

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    final ok = await context.read<FeedCubit>().publish(_text.text);
    if (ok) {
      _text.clear();
      if (mounted) FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc b) => b.state.user);
    final publishing = context.select((FeedCubit c) => c.state.publishing);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: AppCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UserAvatar(name: user?.username ?? '?', avatar: user?.avatar),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      hintText: 'Partage un exploit, défie tes amis…',
                      counterText: '',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                  AppButton(label: 'Publier', icon: Icons.send_rounded, compact: true, expand: false, loading: publishing, onPressed: _publish),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});

  final Post post;

  Future<void> _confirmDelete(BuildContext context) async {
    final cubit = context.read<FeedCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce message ?'),
        content: const Text('Il disparaîtra du fil pour tout le monde.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true) await cubit.delete(post);
  }

  @override
  Widget build(BuildContext context) {
    final me = context.select((AuthBloc b) => b.state.user);
    final canDelete = me != null && (me.id == post.author.id || me.role.canModerate);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () => context.push('/users/${post.author.username}'),
                  child: UserAvatar(name: post.author.username, avatar: post.author.avatar),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(post.author.username, style: Theme.of(context).textTheme.titleSmall),
                      Text('Niv. ${post.author.level} · ${timeAgo(post.createdAt)}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                if (canDelete)
                  IconButton(
                    tooltip: 'Supprimer',
                    icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.textFaint),
                    onPressed: () => _confirmDelete(context),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(post.content, style: Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 15)),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () {
                    Haptics.selectionClick();
                    context.read<FeedCubit>().toggleLike(post);
                  },
                  icon: Icon(
                    post.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: post.likedByMe ? AppColors.ember : AppColors.textMuted,
                    size: 20,
                  ),
                  label: Text(
                    compactNumber(post.likes),
                    style: AppType.number(14, color: post.likedByMe ? AppColors.ember : AppColors.textMuted, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
