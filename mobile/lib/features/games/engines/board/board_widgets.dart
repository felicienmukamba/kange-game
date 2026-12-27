import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Shows whose turn it is (or the result) above a board. Each seat can have
/// a colour, shown as a dot before the player's name.
class TurnBanner extends StatelessWidget {
  const TurnBanner({
    super.key,
    required this.players,
    required this.current,
    required this.me,
    this.winner,
    this.draw = false,
    this.colors = const [],
    this.passAndPlay = false,
  });

  final List<String> players;
  final String? current;
  final String me;
  final String? winner;
  final bool draw;
  final List<Color> colors;
  final bool passAndPlay;

  Color? _color(String? p) {
    final i = p == null ? -1 : players.indexOf(p);
    return i >= 0 && i < colors.length ? colors[i] : null;
  }

  @override
  Widget build(BuildContext context) {
    final (text, color, icon, seat) = switch ((winner, draw)) {
      (final String w, _) => (w == me && !passAndPlay ? 'Victoire' : '$w gagne', AppColors.gold, Icons.emoji_events_rounded, _color(w)),
      (_, true) => ('Match nul', AppColors.sky, Icons.handshake_outlined, null),
      _ =>
        current == me && !passAndPlay
            ? ('À toi de jouer', AppColors.volt, Icons.touch_app_rounded, _color(me))
            : ('Tour de ${current ?? '…'}', AppColors.textMuted, Icons.hourglass_top_rounded, _color(current)),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.tint(color, 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: color == AppColors.textMuted ? AppColors.textMuted : color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: color == AppColors.textMuted ? AppColors.text : color),
            ),
          ),
          if (seat != null) ...[
            const SizedBox(width: 10),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: seat,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.lineStrong),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Player chips with scores.
class ScoreStrip extends StatelessWidget {
  const ScoreStrip({super.key, required this.players, required this.scores, this.highlight});

  final List<String> players;
  final Map<String, int> scores;
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final p in players)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p == highlight ? AppColors.volt.withValues(alpha: 0.25) : AppColors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p == highlight ? AppColors.volt : AppColors.line),
              ),
              child: Text('$p · ${scores[p] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
        ],
      ),
    );
  }
}
