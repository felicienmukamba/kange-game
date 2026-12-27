import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Emojis floating up the right edge, driven by one [Ticker] and one
/// [CustomPainter] — hundreds of reactions cost a single repaint per frame
/// and zero widget rebuilds. At most [maxParticles] are alive at once.
class FloatingReactions extends StatefulWidget {
  const FloatingReactions({super.key, required this.stream, this.maxParticles = 60});

  final Stream<String> stream;
  final int maxParticles;

  @override
  State<FloatingReactions> createState() => _FloatingReactionsState();
}

class _Particle {
  _Particle(this.emoji, this.x, this.drift, this.speed);

  final String emoji;
  final double x;
  final double drift;
  final double speed;
  double age = 0;
}

class _FloatingReactionsState extends State<FloatingReactions> with SingleTickerProviderStateMixin {
  final _particles = <_Particle>[];
  final _repaint = ValueNotifier<int>(0);
  final _random = Random();
  late final Ticker _ticker = createTicker(_tick);
  StreamSubscription<String>? _sub;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _sub = widget.stream.listen(_spawn);
  }

  void _spawn(String emoji) {
    if (_particles.length >= widget.maxParticles) _particles.removeAt(0);
    _particles.add(_Particle(emoji, 0.55 + _random.nextDouble() * 0.4, _random.nextDouble() * 2 - 1, 0.25 + _random.nextDouble() * 0.2));
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero ? 0.016 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    for (final p in _particles) {
      p.age += dt * p.speed;
    }
    _particles.removeWhere((p) => p.age >= 1);
    _repaint.value++;
    if (_particles.isEmpty) _ticker.stop();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: _ReactionsPainter(_particles, _repaint), size: Size.infinite),
      ),
    );
  }
}

class _ReactionsPainter extends CustomPainter {
  _ReactionsPainter(this.particles, Listenable repaint) : super(repaint: repaint);

  final List<_Particle> particles;
  final Map<String, TextPainter> _cache = {};

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final tp = _cache.putIfAbsent(
        p.emoji,
        () => TextPainter(
          text: TextSpan(text: p.emoji, style: const TextStyle(fontSize: 30)),
          textDirection: TextDirection.ltr,
        )..layout(),
      );
      final y = size.height * (0.95 - p.age * 0.85);
      final x = size.width * p.x + sin(p.age * 9) * 14 * p.drift;
      // Shrink instead of fading: a per-particle opacity layer would cost an offscreen pass each.
      final scale = p.age < 0.15 ? p.age / 0.15 : (1 - (p.age - 0.7).clamp(0, 0.3) / 0.3);
      canvas
        ..save()
        ..translate(x, y)
        ..scale(scale.clamp(0.05, 1).toDouble());
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ReactionsPainter old) => false;
}
