import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/services/haptics.dart';

/// Top bar shown by most engines: progress, score and an optional timer.
class GameHud extends StatelessWidget {
  const GameHud({super.key, required this.score, this.round, this.total, this.timer, this.extra, this.scoreLabel = 'pts'});

  final int score;
  final int? round;
  final int? total;
  final Widget? timer;
  final Widget? extra;
  final String scoreLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (round != null && total != null)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${round! + 1}', style: AppType.number(18)),
                      TextSpan(
                        text: ' / $total',
                        style: AppType.number(14, color: AppColors.textFaint, weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              const Spacer(),
              ?extra,
              const SizedBox(width: 12),
              _ScoreCounter(score: score, label: scoreLabel),
            ],
          ),
          if (timer != null) ...[const SizedBox(height: 10), timer!],
        ],
      ),
    );
  }
}

class _ScoreCounter extends StatelessWidget {
  const _ScoreCounter({required this.score, required this.label});

  final int score;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: score.toDouble()),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, v, _) => Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: v.round().toString(),
              style: AppType.number(22, color: AppColors.volt),
            ),
            TextSpan(
              text: ' $label',
              style: AppType.number(12, color: AppColors.textMuted, weight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

enum AnswerState { idle, selected, correct, wrong, disabled }

/// A tappable answer (quiz options, true/false, polls…).
class AnswerButton extends StatelessWidget {
  const AnswerButton({super.key, required this.label, required this.onTap, this.state = AnswerState.idle, this.leading, this.color});

  final String label;
  final VoidCallback? onTap;
  final AnswerState state;

  /// Short key shown in a box on the left ("A", "1"…).
  final String? leading;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final (bg, border, keyBg, keyFg) = switch (state) {
      AnswerState.correct => (AppColors.tint(AppColors.success, 0.18), AppColors.success, AppColors.success, AppColors.ink),
      AnswerState.wrong => (AppColors.tint(AppColors.danger, 0.18), AppColors.danger, AppColors.danger, Colors.white),
      AnswerState.selected => (AppColors.tint(AppColors.volt, 0.14), AppColors.volt, AppColors.volt, AppColors.onVolt),
      AnswerState.disabled => (AppColors.surface, AppColors.line, AppColors.surfaceHigh, AppColors.textFaint),
      AnswerState.idle => (AppColors.surface, color ?? AppColors.lineStrong, AppColors.surfaceHigher, AppColors.textMuted),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpace.radius),
        border: Border.all(color: border, width: state == AnswerState.idle || state == AnswerState.disabled ? 1 : 1.5),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpace.radius),
          onTap: state == AnswerState.idle ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                if (leading != null) ...[
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: keyBg, borderRadius: BorderRadius.circular(7)),
                    child: Text(leading!, style: AppType.number(13.5, color: keyFg)),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      color: state == AnswerState.disabled ? AppColors.textFaint : AppColors.text,
                    ),
                  ),
                ),
                if (state == AnswerState.correct) const Icon(Icons.check_rounded, color: AppColors.success),
                if (state == AnswerState.wrong) const Icon(Icons.close_rounded, color: AppColors.danger),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The question / prompt block at the top of knowledge games.
class PromptCard extends StatelessWidget {
  const PromptCard({super.key, required this.text, this.icon, this.fontSize = 20, this.overline});

  final String text;
  final IconData? icon;
  final double fontSize;
  final String? overline;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpace.radiusLg),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null || overline != null) ...[
            Row(
              children: [
                if (icon != null) ...[Icon(icon, size: 16, color: AppColors.volt), const SizedBox(width: 6)],
                if (overline != null) Text(overline!.toUpperCase(), style: AppType.overline),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Text(
            text,
            style: TextStyle(fontFamily: AppType.display, fontSize: fontSize, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: -0.2),
          ),
        ],
      ),
    );
  }
}

/// "3, 2, 1" before action games so the player is ready.
class ReadyCountdown extends StatefulWidget {
  const ReadyCountdown({super.key, required this.onDone, this.title, this.subtitle});

  final VoidCallback onDone;
  final String? title;
  final String? subtitle;

  @override
  State<ReadyCountdown> createState() => _ReadyCountdownState();
}

class _ReadyCountdownState extends State<ReadyCountdown> {
  int _count = 3;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 700), (t) {
      if (_count <= 1) {
        t.cancel();
        widget.onDone();
      } else {
        setState(() => _count--);
        Haptics.selectionClick();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.title != null) Text(widget.title!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            if (widget.subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  widget.subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
            const SizedBox(height: 28),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 1.3, end: 1.0).animate(a), child: c),
              ),
              child: Text(
                '$_count',
                key: ValueKey(_count),
                style: AppType.number(112, color: AppColors.volt),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Drives a real-time game at the display refresh rate without rebuilding widgets:
/// subclasses update their model in [tick] and a [CustomPainter] listening to this
/// notifier repaints. Pauses automatically with the ticker (app in background).
abstract class GameLoop extends ChangeNotifier {
  Ticker? _ticker;
  Duration _last = Duration.zero;
  bool _running = false;

  bool get running => _running;

  void attach(TickerProvider vsync) {
    _ticker ??= vsync.createTicker(_onTick);
  }

  void start() {
    if (_running) return;
    _running = true;
    _last = Duration.zero;
    _ticker?.start();
  }

  void stop() {
    _running = false;
    _ticker?.stop();
  }

  void _onTick(Duration elapsed) {
    if (!_running) return;
    final dt = _last == Duration.zero ? 1 / 60 : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    // Clamp long frames (debugger, background) so physics never explodes.
    tick(dt.clamp(0, 1 / 20).toDouble());
    notifyListeners();
  }

  /// Advance the simulation by [dt] seconds.
  void tick(double dt);

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }
}

/// Short feedback message ("Bonne réponse", "Raté").
class FeedbackBanner extends StatelessWidget {
  const FeedbackBanner({super.key, required this.text, required this.positive});

  final String text;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final color = positive ? AppColors.success : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.tint(color, 0.16),
        borderRadius: BorderRadius.circular(AppSpace.radius),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(positive ? Icons.check_circle_rounded : Icons.cancel_rounded, color: color, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

/// Lays out an engine's body with consistent padding and a max width on tablets / desktop.
class EngineBody extends StatelessWidget {
  const EngineBody({super.key, required this.child, this.maxWidth = 560});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child),
      ),
    );
  }
}

/// Thin progress bar fed by a fraction (for loop-driven games).
class ProgressBarTimer extends StatelessWidget {
  const ProgressBarTimer({super.key, required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0, 1).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: f,
        minHeight: 6,
        backgroundColor: AppColors.line,
        valueColor: AlwaysStoppedAnimation(f > 0.25 ? AppColors.volt : AppColors.ember),
      ),
    );
  }
}

/// A big square key used by number pads, letters and choice grids.
class GameKey extends StatelessWidget {
  const GameKey({super.key, required this.label, required this.onTap, this.state = AnswerState.idle, this.fontSize = 20, this.width, this.height = 52});

  final String label;
  final VoidCallback? onTap;
  final AnswerState state;
  final double fontSize;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      AnswerState.correct => (AppColors.success, AppColors.ink),
      AnswerState.wrong => (AppColors.tint(AppColors.danger, 0.4), AppColors.textMuted),
      AnswerState.selected => (AppColors.volt, AppColors.onVolt),
      AnswerState.disabled => (AppColors.surface, AppColors.textFaint),
      AnswerState.idle => (AppColors.surfaceHigh, AppColors.text),
    };
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: AppColors.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: state == AnswerState.idle ? onTap : null,
          child: Center(
            child: Text(label, style: AppType.number(fontSize, color: fg)),
          ),
        ),
      ),
    );
  }
}
