import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// A die drawn with pips (no font glyphs). `value == null` shows a blank,
/// "ready to roll" face with a subtle dashed hint.
class DiceFace extends StatelessWidget {
  const DiceFace({super.key, required this.value, this.size = 64, this.color = AppColors.text, this.pip = AppColors.ink});

  final int? value;
  final double size;
  final Color color;
  final Color pip;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _DicePainter(value, color, pip)),
  );
}

class _DicePainter extends CustomPainter {
  const _DicePainter(this.value, this.color, this.pip);

  final int? value;
  final Color color;
  final Color pip;

  static const _layout = <int, List<(double, double)>>{
    1: [(0.5, 0.5)],
    2: [(0.27, 0.27), (0.73, 0.73)],
    3: [(0.27, 0.27), (0.5, 0.5), (0.73, 0.73)],
    4: [(0.27, 0.27), (0.73, 0.27), (0.27, 0.73), (0.73, 0.73)],
    5: [(0.27, 0.27), (0.73, 0.27), (0.5, 0.5), (0.27, 0.73), (0.73, 0.73)],
    6: [(0.27, 0.25), (0.73, 0.25), (0.27, 0.5), (0.73, 0.5), (0.27, 0.75), (0.73, 0.75)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = RRect.fromRectAndRadius(Offset.zero & Size.square(s), Radius.circular(s * 0.2));
    canvas.drawRRect(rect, Paint()..color = color);
    final v = value;
    if (v == null) {
      final p = Paint()
        ..color = pip.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.05;
      canvas.drawRRect(rect.deflate(s * 0.16), p);
      return;
    }
    final paint = Paint()..color = v == 1 ? AppColors.ember : pip;
    for (final (x, y) in _layout[v.clamp(1, 6)]!) {
      canvas.drawCircle(Offset(x * s, y * s), s * (v == 1 ? 0.12 : 0.085), paint);
    }
  }

  @override
  bool shouldRepaint(_DicePainter old) => old.value != value || old.color != color;
}
