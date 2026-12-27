import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Arcade sprites drawn as flat vector shapes in the brand palette.
///
/// Games keep naming their sprites with a short key (historically an emoji,
/// e.g. `'⭐'`), so game logic stays readable; the drawing never depends on an
/// emoji font, which avoids blank glyphs on web while the font loads and keeps
/// every game in the same visual language. Unknown keys fall back to text.
class EmojiSprites {
  final Map<String, TextPainter> _text = {};
  final Paint _p = Paint()..isAntiAlias = true;

  void draw(Canvas canvas, String key, Offset c, double size) {
    final r = size / 2;
    switch (key) {
      case '🍎':
        _fill(canvas, AppColors.ember, (cv, p) => cv.drawCircle(c + Offset(0, r * 0.08), r * 0.78, p));
        _fill(canvas, AppColors.mint, (cv, p) => cv.drawOval(Rect.fromCenter(center: c + Offset(r * 0.28, -r * 0.72), width: r * 0.6, height: r * 0.3), p));
        _fill(canvas, Colors.white.withValues(alpha: 0.35), (cv, p) => cv.drawCircle(c + Offset(-r * 0.3, -r * 0.2), r * 0.16, p));
      case '🪙':
        _fill(canvas, AppColors.gold, (cv, p) => cv.drawCircle(c, r * 0.82, p));
        _stroke(canvas, const Color(0xFFB98213), r * 0.12, (cv, p) => cv.drawCircle(c, r * 0.55, p));
        _fill(canvas, Colors.white.withValues(alpha: 0.4), (cv, p) => cv.drawCircle(c + Offset(-r * 0.32, -r * 0.32), r * 0.14, p));
      case '💣':
        _stroke(canvas, AppColors.textMuted, r * 0.1, (cv, p) => cv.drawLine(c + Offset(r * 0.3, -r * 0.5), c + Offset(r * 0.55, -r * 0.85), p));
        _fill(canvas, AppColors.surfaceHigher, (cv, p) => cv.drawCircle(c + Offset(0, r * 0.1), r * 0.72, p));
        _stroke(canvas, AppColors.danger, r * 0.1, (cv, p) => cv.drawCircle(c + Offset(0, r * 0.1), r * 0.72, p));
        _fill(canvas, AppColors.ember, (cv, p) => cv.drawCircle(c + Offset(r * 0.58, -r * 0.9), r * 0.16, p));
      case '☄️':
        _fill(canvas, AppColors.ember.withValues(alpha: 0.35), (cv, p) {
          cv.drawPath(
            Path()
              ..moveTo(c.dx - r * 0.55, c.dy)
              ..lineTo(c.dx, c.dy - r * 1.6)
              ..lineTo(c.dx + r * 0.55, c.dy)
              ..close(),
            p,
          );
        });
        _fill(canvas, AppColors.ember, (cv, p) => cv.drawCircle(c, r * 0.6, p));
        _fill(canvas, AppColors.gold, (cv, p) => cv.drawCircle(c + Offset(-r * 0.12, r * 0.1), r * 0.28, p));
      case '🪨':
        _fill(canvas, AppColors.lineStrong, (cv, p) => cv.drawPath(_poly(c, r * 0.8, const [0.9, 1.0, 0.75, 0.95, 0.8, 1.0, 0.85], 0.4), p));
        _fill(canvas, Colors.white.withValues(alpha: 0.08), (cv, p) => cv.drawCircle(c + Offset(-r * 0.2, -r * 0.25), r * 0.3, p));
      case '⚡':
        _fill(canvas, AppColors.gold, (cv, p) {
          cv.drawPath(
            Path()
              ..moveTo(c.dx + r * 0.15, c.dy - r)
              ..lineTo(c.dx - r * 0.55, c.dy + r * 0.12)
              ..lineTo(c.dx - r * 0.02, c.dy + r * 0.12)
              ..lineTo(c.dx - r * 0.2, c.dy + r)
              ..lineTo(c.dx + r * 0.55, c.dy - r * 0.15)
              ..lineTo(c.dx + r * 0.02, c.dy - r * 0.15)
              ..close(),
            p,
          );
        });
      case '💉':
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(-pi / 4);
        _fill(
          canvas,
          AppColors.mint,
          (cv, p) => cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: r * 0.7, height: r * 1.7), Radius.circular(r * 0.35)), p),
        );
        _fill(
          canvas,
          Colors.white,
          (cv, p) => cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-r * 0.35, 0, r * 0.7, r * 0.85), Radius.circular(r * 0.35)), p),
        );
        canvas.restore();
      case '🦠':
        for (var i = 0; i < 8; i++) {
          final a = i * pi / 4;
          _fill(canvas, AppColors.lilac, (cv, p) => cv.drawCircle(c + Offset(cos(a), sin(a)) * r * 0.78, r * 0.16, p));
        }
        _fill(canvas, AppColors.lilac, (cv, p) => cv.drawCircle(c, r * 0.6, p));
        _fill(canvas, AppColors.ink.withValues(alpha: 0.35), (cv, p) => cv.drawCircle(c + Offset(r * 0.18, r * 0.1), r * 0.14, p));
      case '🧺':
        _fill(canvas, AppColors.volt, (cv, p) {
          cv.drawPath(
            Path()
              ..moveTo(c.dx - r, c.dy - r * 0.2)
              ..lineTo(c.dx + r, c.dy - r * 0.2)
              ..lineTo(c.dx + r * 0.7, c.dy + r * 0.7)
              ..lineTo(c.dx - r * 0.7, c.dy + r * 0.7)
              ..close(),
            p,
          );
        });
        _stroke(canvas, AppColors.onVolt.withValues(alpha: 0.35), r * 0.08, (cv, p) {
          for (final x in [-0.45, 0.0, 0.45]) {
            cv.drawLine(c + Offset(r * x, -r * 0.05), c + Offset(r * x * 0.8, r * 0.6), p);
          }
        });
      case '🛸':
        _fill(canvas, AppColors.volt, (cv, p) => cv.drawOval(Rect.fromCenter(center: c + Offset(0, -r * 0.2), width: r * 0.9, height: r * 0.8), p));
        _fill(canvas, AppColors.sky, (cv, p) => cv.drawOval(Rect.fromCenter(center: c + Offset(0, r * 0.15), width: r * 2, height: r * 0.7), p));
        for (final x in [-0.55, 0.0, 0.55]) {
          _fill(canvas, AppColors.ink, (cv, p) => cv.drawCircle(c + Offset(r * x, r * 0.15), r * 0.09, p));
        }
      case '❤️':
        _fill(canvas, AppColors.rose, (cv, p) {
          final s = r * 0.9;
          cv.drawPath(
            Path()
              ..moveTo(c.dx, c.dy + s * 0.85)
              ..cubicTo(c.dx - s * 1.3, c.dy, c.dx - s * 0.7, c.dy - s * 1.0, c.dx, c.dy - s * 0.35)
              ..cubicTo(c.dx + s * 0.7, c.dy - s * 1.0, c.dx + s * 1.3, c.dy, c.dx, c.dy + s * 0.85)
              ..close(),
            p,
          );
        });
      case '🐤':
        _fill(canvas, AppColors.gold, (cv, p) => cv.drawCircle(c, r * 0.78, p));
        _fill(
          canvas,
          const Color(0xFFD99A1E),
          (cv, p) => cv.drawOval(Rect.fromCenter(center: c + Offset(-r * 0.2, r * 0.15), width: r * 0.8, height: r * 0.5), p),
        );
        _fill(canvas, Colors.white, (cv, p) => cv.drawCircle(c + Offset(r * 0.3, -r * 0.25), r * 0.24, p));
        _fill(canvas, AppColors.ink, (cv, p) => cv.drawCircle(c + Offset(r * 0.36, -r * 0.25), r * 0.11, p));
        _fill(canvas, AppColors.ember, (cv, p) {
          cv.drawPath(
            Path()
              ..moveTo(c.dx + r * 0.62, c.dy - r * 0.05)
              ..lineTo(c.dx + r * 1.05, c.dy + r * 0.08)
              ..lineTo(c.dx + r * 0.62, c.dy + r * 0.25)
              ..close(),
            p,
          );
        });
      case '⭐':
        _fill(canvas, AppColors.gold, (cv, p) => cv.drawPath(_star(c, r * 0.95, r * 0.42), p));
      case '📱':
        final body = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: r * 1.05, height: r * 1.9), Radius.circular(r * 0.18));
        _fill(canvas, AppColors.surfaceHigher, (cv, p) => cv.drawRRect(body, p));
        _stroke(canvas, AppColors.lineStrong, r * 0.05, (cv, p) => cv.drawRRect(body, p));
        _fill(canvas, AppColors.tint(AppColors.volt, 0.25), (cv, p) => cv.drawRRect(body.deflate(r * 0.1), p));
        _fill(
          canvas,
          AppColors.ink,
          (cv, p) =>
              cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, -r * 0.82), width: r * 0.3, height: r * 0.07), Radius.circular(r)), p),
        );
      case '🏃':
        final body = RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: r * 1.5, height: r * 1.7), Radius.circular(r * 0.35));
        _fill(canvas, AppColors.volt, (cv, p) => cv.drawRRect(body, p));
        _fill(canvas, AppColors.ember, (cv, p) => cv.drawRect(Rect.fromLTWH(c.dx - r * 0.75, c.dy - r * 0.1, r * 1.5, r * 0.22), p));
        _fill(canvas, AppColors.ink, (cv, p) => cv.drawCircle(c + Offset(r * 0.32, -r * 0.42), r * 0.13, p));
      case '🌵':
        _fill(canvas, AppColors.mint, (cv, p) {
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: r * 0.55, height: r * 2), Radius.circular(r * 0.27)), p);
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(c.dx - r * 0.85, c.dy - r * 0.45, r * 0.38, r * 0.85), Radius.circular(r * 0.19)), p);
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(c.dx + r * 0.47, c.dy - r * 0.7, r * 0.38, r * 0.75), Radius.circular(r * 0.19)), p);
          cv.drawRect(Rect.fromLTWH(c.dx - r * 0.7, c.dy + r * 0.1, r * 0.5, r * 0.3), p);
          cv.drawRect(Rect.fromLTWH(c.dx + r * 0.2, c.dy - r * 0.15, r * 0.45, r * 0.3), p);
        });
      case '🔥':
        _fill(canvas, AppColors.ember, (cv, p) => cv.drawPath(_flame(c, r), p));
        _fill(canvas, AppColors.gold, (cv, p) => cv.drawPath(_flame(c + Offset(0, r * 0.3), r * 0.55), p));
      case '🦂':
        _fill(canvas, AppColors.rose, (cv, p) => cv.drawPath(_star(c + Offset(0, r * 0.15), r * 0.95, r * 0.5, points: 6), p));
        _fill(canvas, AppColors.ink, (cv, p) => cv.drawCircle(c + Offset(0, r * 0.15), r * 0.2, p));
      default:
        final tp = _text.putIfAbsent(
          '$key@${size.round()}',
          () => TextPainter(
            text: TextSpan(
              text: key,
              style: TextStyle(fontSize: size),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
        );
        tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _fill(Canvas canvas, Color color, void Function(Canvas, Paint) draw) {
    _p
      ..style = PaintingStyle.fill
      ..color = color;
    draw(canvas, _p);
  }

  void _stroke(Canvas canvas, Color color, double width, void Function(Canvas, Paint) draw) {
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;
    draw(canvas, _p);
  }

  static Path _star(Offset c, double outer, double inner, {int points = 5}) {
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final a = -pi / 2 + i * pi / points;
      final rad = i.isEven ? outer : inner;
      final pt = c + Offset(cos(a), sin(a)) * rad;
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }

  static Path _poly(Offset c, double r, List<double> radii, double phase) {
    final path = Path();
    for (var i = 0; i < radii.length; i++) {
      final a = phase + i * 2 * pi / radii.length;
      final pt = c + Offset(cos(a), sin(a)) * r * radii[i];
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }

  static Path _flame(Offset c, double r) => Path()
    ..moveTo(c.dx, c.dy - r)
    ..cubicTo(c.dx + r * 0.9, c.dy - r * 0.1, c.dx + r * 0.8, c.dy + r * 0.9, c.dx, c.dy + r * 0.9)
    ..cubicTo(c.dx - r * 0.8, c.dy + r * 0.9, c.dx - r * 0.9, c.dy - r * 0.1, c.dx, c.dy - r)
    ..close();

  void dispose() {
    for (final tp in _text.values) {
      tp.dispose();
    }
    _text.clear();
  }
}
