import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart' show VideoTrackRenderer, VideoViewFit;

import '../../../../app/di.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../creator/presentation/creator_page.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/ui_kit.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../chat/chat_cubit.dart';
import '../../../chat/chat_panel.dart';
import '../../../quiz_room/presentation/quiz_room_bloc.dart';
import '../../../quiz_room/presentation/quiz_room_page.dart';
import '../../data/live_repository.dart';
import '../../data/live_video.dart';
import '../live_room_bloc.dart';
import '../widgets/floating_reactions.dart';
import '../../../../core/services/haptics.dart';

const _reactionEmojis = ['❤️', '🔥', '😂', '👏', '😮', '🎉', '💯', '👑'];

class LiveRoomPage extends StatefulWidget {
  const LiveRoomPage({super.key, required this.room, this.isHost = false});

  final String room;
  final bool isHost;

  @override
  State<LiveRoomPage> createState() => _LiveRoomPageState();
}

class _LiveRoomPageState extends State<LiveRoomPage> {
  late final LiveRoomBloc _bloc = LiveRoomBloc(repository: sl(), realtime: sl(), room: widget.room, isHost: widget.isHost)..add(const LiveRoomOpened());
  late final ChatCubit _chat = ChatCubit(realtime: sl(), room: widget.room);
  LiveVideo? _video;

  void _ensureVideo(String host) {
    if (_video != null) return;
    _video = LiveVideo(repository: sl<LiveRepository>(), room: widget.room, host: host, isHost: widget.isHost);
    unawaited(_video!.connect());
  }

  @override
  void dispose() {
    _video?.dispose();
    unawaited(_bloc.close());
    unawaited(_chat.close());
    super.dispose();
  }

  Future<bool> _confirmLeave() async {
    if (!widget.isHost) return true;
    final end = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Terminer le live ?'),
        content: const Text('Tes spectateurs seront déconnectés.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Rester')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Terminer')),
        ],
      ),
    );
    if (end == true) _bloc.add(const LiveEndRequested());
    return end ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _bloc),
        BlocProvider.value(value: _chat),
      ],
      child: PopScope(
        canPop: !widget.isHost,
        onPopInvokedWithResult: (didPop, _) async {
          if (!didPop && await _confirmLeave() && context.mounted) context.pop();
        },
        child: BlocConsumer<LiveRoomBloc, LiveRoomState>(
          listenWhen: (a, b) => a.error != b.error || a.coins != b.coins || (!a.ended && b.ended),
          listener: (context, s) {
            if (s.error != null) showSnack(context, s.error!, error: true);
            if (s.coins != null) context.read<AuthBloc>().add(AuthStatsPatched(coins: s.coins));
            if (s.ended && !widget.isHost) showSnack(context, 'Le live est terminé.');
          },
          builder: (context, s) {
            if (s.loading) return const Scaffold(body: LoadingView(message: 'Connexion au live…'));
            final session = s.session;
            if (s.ended || session == null) {
              return Scaffold(
                appBar: AppBar(),
                body: EmptyView(
                  icon: Icons.sensors_off_rounded,
                  title: 'Ce live est terminé',
                  message: 'Le streamer a coupé la diffusion. D\'autres lives sont peut-être en cours.',
                  action: AppButton.secondary(label: 'Voir les autres lives', expand: false, onPressed: () => context.go('/live')),
                ),
              );
            }
            _ensureVideo(session.host);
            return Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                children: [
                  Positioned.fill(
                    child: _VideoLayer(video: _video!, host: session.host, avatar: session.hostAvatar),
                  ),
                  // Readability gradient behind overlays.
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.black54, Colors.transparent, Colors.transparent, Colors.black87],
                            stops: [0, 0.2, 0.5, 1],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(child: FloatingReactions(stream: _bloc.reactions)),
                  SafeArea(
                    child: Column(
                      children: [
                        _TopBar(
                          session: session,
                          viewers: s.viewers,
                          isHost: widget.isHost,
                          video: _video!,
                          onClose: () async {
                            if (await _confirmLeave() && context.mounted) context.pop();
                          },
                        ),
                        _GiftTicker(stream: _bloc.gifts),
                        if (s.poll != null) _PollCard(poll: s.poll!, myVote: s.myVote, isHost: widget.isHost),
                        if (s.quizRoomId != null) _QuizBanner(roomId: s.quizRoomId!),
                        const Spacer(),
                        SizedBox(
                          height: MediaQuery.sizeOf(context).height * 0.32,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Expanded(child: ChatPanel(overlay: true, hint: 'Dis quelque chose…')),
                              _SideActions(isHost: widget.isHost, room: widget.room),
                            ],
                          ),
                        ),
                      ],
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

class _VideoLayer extends StatelessWidget {
  const _VideoLayer({required this.video, required this.host, this.avatar});

  final LiveVideo video;
  final String host;
  final String? avatar;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: video,
      builder: (context, _) {
        final track = video.track;
        if (track != null) return RepaintBoundary(child: VideoTrackRenderer(track, fit: VideoViewFit.cover));
        final message = switch (video.status) {
          LiveVideoStatus.connecting || LiveVideoStatus.idle => 'Connexion vidéo…',
          LiveVideoStatus.unavailable => 'Live audio-texte : la vidéo n\'est pas configurée sur ce serveur',
          LiveVideoStatus.failed => video.error ?? 'Vidéo indisponible',
          LiveVideoStatus.connected => video.isHost ? 'Caméra coupée' : 'En attente de la caméra de $host…',
        };
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.tint(AppColors.forSeed(host), 0.3), AppColors.ink],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                UserAvatar(name: host, avatar: avatar, size: 96),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.session, required this.viewers, required this.isHost, required this.video, required this.onClose});

  final LiveSession session;
  final int viewers;
  final bool isHost;
  final LiveVideo video;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.push('/users/${session.host}'),
            child: UserAvatar(name: session.host, avatar: session.hostAvatar, size: 40, ring: AppColors.ember),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(session.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Tag('Live', color: AppColors.ember, filled: true),
                    const SizedBox(width: 8),
                    const Icon(Icons.visibility_outlined, size: 14, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(
                      '${compactNumber(viewers)} · ${session.host}',
                      style: AppType.number(12, color: AppColors.textMuted, weight: FontWeight.w500),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isHost)
            ListenableBuilder(
              listenable: video,
              builder: (context, _) => Row(
                children: [
                  IconButton(tooltip: 'Micro', onPressed: video.toggleMic, icon: Icon(video.micOn ? Icons.mic_rounded : Icons.mic_off_rounded)),
                  IconButton(
                    tooltip: 'Caméra',
                    onPressed: video.toggleCamera,
                    icon: Icon(video.cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded),
                  ),
                ],
              ),
            ),
          IconButton(
            tooltip: isHost ? 'Arrêter le live' : 'Quitter',
            onPressed: onClose,
            icon: Icon(isHost ? Icons.stop_circle_outlined : Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _SideActions extends StatelessWidget {
  const _SideActions({required this.isHost, required this.room});

  final bool isHost;
  final String room;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<LiveRoomBloc>();
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isHost) ...[
            _RoundButton(icon: Icons.poll_outlined, label: 'Sondage', onTap: () => _openPoll(context, bloc)),
            _RoundButton(icon: Icons.quiz_outlined, label: 'Quiz', onTap: () => _startQuiz(context, bloc)),
          ] else
            _RoundButton(icon: Icons.redeem_rounded, label: 'Cadeau', color: AppColors.gold, onTap: () => _gift(context, bloc)),
          _RoundButton(
            icon: Icons.favorite_rounded,
            label: 'Réagir',
            color: AppColors.ember,
            onTap: () => bloc.add(const LiveReactionSent('❤️')),
            onLongPress: () => _reactionPicker(context, bloc),
          ),
        ],
      ),
    );
  }

  Future<void> _reactionPicker(BuildContext context, LiveRoomBloc bloc) => showModalBottomSheet<void>(
    context: context,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        children: [
          for (final e in _reactionEmojis)
            IconButton(
              iconSize: 36,
              onPressed: () {
                Haptics.selectionClick();
                bloc.add(LiveReactionSent(e));
              },
              icon: Text(e, style: const TextStyle(fontSize: 32)),
            ),
        ],
      ),
    ),
  );

  Future<void> _gift(BuildContext context, LiveRoomBloc bloc) async {
    final coins = context.read<AuthBloc>().state.user?.coins ?? 0;
    final pick = await showModalBottomSheet<(int, String)>(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text('Envoyer un cadeau', style: Theme.of(context).textTheme.titleLarge)),
                CoinBadge(coins: coins, compact: false),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Le streamer reçoit les coins. Un cadeau envoyé est définitif.', style: Theme.of(context).textTheme.bodySmall),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final (amount, emoji) in const [(5, '🌹'), (20, '🍕'), (50, '🏆'), (100, '💎'), (500, '🚀'), (1000, '👑')])
                  SizedBox(
                    width: 96,
                    child: OutlinedButton(
                      onPressed: amount <= coins ? () => Navigator.pop(context, (amount, emoji)) : null,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(emoji, style: const TextStyle(fontSize: 26)),
                          Text(groupedNumber(amount), style: AppType.number(13, color: AppColors.gold)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (pick != null) bloc.add(LiveGiftSent(pick.$1, pick.$2));
  }

  Future<void> _openPoll(BuildContext context, LiveRoomBloc bloc) async {
    final question = TextEditingController();
    final options = [TextEditingController(text: 'Oui'), TextEditingController(text: 'Non')];
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Nouveau sondage', style: Theme.of(context).textTheme.titleLarge),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: question,
                decoration: const InputDecoration(labelText: 'Question'),
                maxLength: 120,
              ),
              for (var i = 0; i < options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: options[i],
                    decoration: InputDecoration(labelText: 'Option ${i + 1}'),
                    maxLength: 40,
                  ),
                ),
              if (options.length < 4)
                TextButton.icon(
                  onPressed: () => setState(() => options.add(TextEditingController())),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Ajouter une option'),
                ),
              const SizedBox(height: 8),
              AppButton(label: 'Lancer le sondage', onPressed: () => Navigator.pop(context, true)),
            ],
          ),
        ),
      ),
    );
    if (ok == true && question.text.trim().isNotEmpty) {
      bloc.add(
        LivePollOpened(question.text.trim(), [
          for (final o in options)
            if (o.text.trim().isNotEmpty) o.text.trim(),
        ]),
      );
    }
    question.dispose();
    for (final o in options) {
      o.dispose();
    }
  }

  Future<void> _startQuiz(BuildContext context, LiveRoomBloc bloc) async {
    final topic = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quiz pour ton audience', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Choisis un thème : 10 questions, tout le monde joue en même temps.', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in creatorTopics.entries)
                  ActionChip(
                    avatar: Icon(e.value.$2, size: 16, color: AppColors.textMuted),
                    label: Text(e.value.$1),
                    onPressed: () => Navigator.pop(context, e.key),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (topic != null) bloc.add(LiveQuizStarted(topic));
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap, this.onLongPress, this.color = AppColors.text});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Pressable(
        onTap: () {
          Haptics.selectionClick();
          onTap();
        },
        onLongPress: onLongPress,
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.ink.withValues(alpha: 0.6),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Icon(icon, size: 23, color: color),
            ),
            const SizedBox(height: 4),
            Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.text)),
          ],
        ),
      ),
    );
  }
}

class _PollCard extends StatelessWidget {
  const _PollCard({required this.poll, required this.myVote, required this.isHost});

  final LivePoll poll;
  final int? myVote;
  final bool isHost;

  @override
  Widget build(BuildContext context) {
    final total = poll.total;
    final showResults = isHost || myVote != null || !poll.open;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(AppSpace.radiusLg),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.poll_outlined, size: 18, color: AppColors.volt),
                    const SizedBox(width: 8),
                    Expanded(child: Text(poll.question, style: Theme.of(context).textTheme.titleSmall)),
                  ],
                ),
              ),
              Text(
                poll.open ? '$total vote${total > 1 ? 's' : ''}' : 'Terminé',
                style: AppType.number(12, color: AppColors.textMuted, weight: FontWeight.w500),
              ),
              if (isHost && poll.open) TextButton(onPressed: () => context.read<LiveRoomBloc>().add(const LivePollClosed()), child: const Text('Clore')),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < poll.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: GestureDetector(
                onTap: showResults ? null : () => context.read<LiveRoomBloc>().add(LiveVoted(i)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpace.radiusSm),
                  child: Stack(
                    children: [
                      Container(height: 36, color: AppColors.surfaceHigh),
                      if (showResults)
                        FractionallySizedBox(
                          widthFactor: total == 0 ? 0 : poll.votes[i] / total,
                          child: Container(height: 36, color: myVote == i ? AppColors.volt.withValues(alpha: 0.35) : AppColors.lineStrong),
                        ),
                      SizedBox(
                        height: 36,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              Expanded(child: Text(poll.options[i], style: Theme.of(context).textTheme.labelLarge)),
                              if (myVote == i)
                                const Padding(
                                  padding: EdgeInsets.only(right: 6),
                                  child: Icon(Icons.check_rounded, size: 16, color: AppColors.volt),
                                ),
                              if (showResults) Text('${total == 0 ? 0 : (poll.votes[i] * 100 / total).round()} %', style: AppType.number(13)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuizBanner extends StatelessWidget {
  const _QuizBanner({required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: AppColors.lilac, foregroundColor: AppColors.ink),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.75,
            child: BlocProvider(
              create: (_) => QuizRoomBloc(realtime: sl(), roomId: roomId),
              child: const QuizRoomView(compact: true),
            ),
          ),
        ),
        icon: const Icon(Icons.quiz_rounded),
        label: const Text('Quiz en direct : participer'),
      ),
    );
  }
}

/// Short-lived "X a envoyé 💎 100" banners.
class _GiftTicker extends StatefulWidget {
  const _GiftTicker({required this.stream});

  final Stream<LiveGift> stream;

  @override
  State<_GiftTicker> createState() => _GiftTickerState();
}

class _GiftTickerState extends State<_GiftTicker> {
  LiveGift? _current;
  Timer? _timer;
  StreamSubscription<LiveGift>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.stream.listen((g) {
      Haptics.mediumImpact();
      setState(() => _current = g);
      _timer?.cancel();
      _timer = Timer(const Duration(seconds: 3), () => mounted ? setState(() => _current = null) : null);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = _current;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: g == null
          ? const SizedBox.shrink()
          : Container(
              key: ValueKey(g),
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.ink.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(g.emoji, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Flexible(child: Text('${g.from} a envoyé ', style: Theme.of(context).textTheme.labelLarge)),
                  Text(groupedNumber(g.amount), style: AppType.number(14, color: AppColors.gold)),
                  const SizedBox(width: 4),
                  const CoinGlyph(size: 14),
                ],
              ),
            ),
    );
  }
}
