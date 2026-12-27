import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/countdown_bar.dart';
import '../../engine/game_run.dart';
import '../common/engine_widgets.dart';
import 'party_solo_engines.dart';
import '../../../../core/services/haptics.dart';

enum _Phase { setup, countdown, performing, rating }

/// Camera / live performance challenges (dance, imitation, rap, acting, fashion…).
///
/// Draw a prompt from the theme, perform against the clock with an optional
/// camera preview (mirror), then get rated — by yourself, or by the group
/// passing the phone (average of the jury's stars). Broadcasters can take the
/// challenge to a live instead.
class PerformanceEngine extends StatefulWidget {
  const PerformanceEngine({super.key, required this.run});

  final GameRun run;

  @override
  State<PerformanceEngine> createState() => _PerformanceEngineState();
}

class _PerformanceEngineState extends State<PerformanceEngine> {
  late final _rnd = widget.run.random();
  late final List<String> _prompts = widget.run.content.performancePrompts(widget.run.game.cfgStr('theme'));
  late String _prompt = _prompts[_rnd.nextInt(_prompts.length)];
  late final Duration _duration = widget.run.timeLimit(20);
  _Phase _phase = _Phase.setup;
  bool _group = false;
  final List<int> _votes = [];
  LocalVideoTrack? _camera;
  bool _cameraLoading = false;
  String? _cameraError;

  @override
  void dispose() {
    unawaited(_releaseCamera());
    super.dispose();
  }

  Future<void> _toggleCamera() async {
    if (_camera != null) {
      await _stopCamera();
      return;
    }
    setState(() {
      _cameraLoading = true;
      _cameraError = null;
    });
    try {
      final track = await LocalVideoTrack.createCameraTrack(const CameraCaptureOptions(cameraPosition: CameraPosition.front));
      if (!mounted) {
        await track.stop();
        return;
      }
      setState(() => _camera = track);
    } catch (_) {
      if (mounted) setState(() => _cameraError = 'Caméra indisponible (autorisation refusée ?)');
    } finally {
      if (mounted) setState(() => _cameraLoading = false);
    }
  }

  Future<void> _stopCamera() async {
    await _releaseCamera();
    if (mounted) setState(() {});
  }

  /// Frees the camera without touching the widget (safe from [dispose]).
  Future<void> _releaseCamera() async {
    final track = _camera;
    _camera = null;
    if (track != null) {
      await track.stop();
      await track.dispose();
    }
  }

  void _finish() {
    final avg = _votes.isEmpty ? 0 : _votes.reduce((a, b) => a + b) / _votes.length;
    final stars = avg.toStringAsFixed(1);
    widget.run.onFinish(
      GameOutcome(
        score: (avg * 20).round(),
        rating: (avg * 20).round(),
        won: avg >= 4,
        summary: _group ? 'Note du jury : $stars/5 (${_votes.length} votes)' : 'Auto-évaluation : $stars/5',
        details: ['Défi : $_prompt'],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (_phase == _Phase.performing)
          GameHud(
            score: 0,
            timer: CountdownBar(duration: _duration, onElapsed: () => setState(() => _phase = _Phase.rating)),
          ),
        Expanded(
          child: EngineBody(
            child: switch (_phase) {
              _Phase.setup => _setup(context),
              _Phase.countdown => ReadyCountdown(title: _prompt, onDone: () => setState(() => _phase = _Phase.performing)),
              _Phase.performing => _performing(),
              _Phase.rating => _rating(),
            },
          ),
        ),
      ],
    );
  }

  Widget _cameraView({double height = 260}) {
    final camera = _camera;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: camera == null
          ? Center(
              child: _cameraLoading
                  ? const CircularProgressIndicator()
                  : Text(_cameraError ?? 'Active la caméra pour te voir (miroir)', style: const TextStyle(color: AppColors.textMuted)),
            )
          : VideoTrackRenderer(camera, fit: VideoViewFit.cover),
    );
  }

  Widget _setup(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        PromptCard(text: _prompt, icon: Icons.movie_filter_outlined, overline: 'Ta scène'),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => setState(() => _prompt = _prompts[_rnd.nextInt(_prompts.length)]),
          icon: const Icon(Icons.casino_outlined),
          label: const Text('Autre défi'),
        ),
        const SizedBox(height: 8),
        _cameraView(height: 200),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _cameraLoading ? null : _toggleCamera,
          icon: Icon(_camera == null ? Icons.videocam_outlined : Icons.videocam_off_outlined),
          label: Text(_camera == null ? 'Activer la caméra' : 'Couper la caméra'),
        ),
        SwitchListTile(
          value: _group,
          onChanged: (v) => setState(() => _group = v),
          title: const Text('Mode groupe'),
          subtitle: const Text('Tes amis notent ta performance en se passant le téléphone'),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () {
            Haptics.mediumImpact();
            setState(() => _phase = _Phase.countdown);
          },
          child: Text('Go ! (${_duration.inSeconds} s)'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => context.push('/live/go?title=${Uri.encodeComponent(widget.run.game.title)}'),
          icon: const Icon(Icons.sensors),
          label: const Text('Relever ce défi en live'),
        ),
      ],
    );
  }

  Widget _performing() {
    return Column(
      children: [
        const SizedBox(height: 8),
        Text(
          _prompt,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _camera == null
              ? const Center(child: Icon(Icons.videocam_off_outlined, size: 96, color: AppColors.textFaint))
              : _cameraView(height: double.infinity),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: () => setState(() => _phase = _Phase.rating), child: const Text('J\'ai terminé')),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _rating() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.celebration_rounded, size: 64, color: AppColors.gold),
        const SizedBox(height: 12),
        if (_group) ...[
          Text('Votes du jury : ${_votes.length}', style: const TextStyle(fontWeight: FontWeight.w800)),
          if (_votes.isNotEmpty)
            Text('Moyenne : ${(_votes.reduce((a, b) => a + b) / _votes.length).toStringAsFixed(1)}', style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 12),
          StarRating(label: 'Juré suivant, ta note :', onRated: (v) => setState(() => _votes.add(v))),
          const SizedBox(height: 12),
          FilledButton(onPressed: _votes.isEmpty ? null : _finish, child: const Text('Résultat')),
        ] else
          StarRating(
            label: 'Sois honnête : comment c\'était ?',
            onRated: (v) {
              _votes.add(v);
              _finish();
            },
          ),
      ],
    );
  }
}
