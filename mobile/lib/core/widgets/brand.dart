import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// The SOSIDE KANGE mark: an Apple-style squircle in a volt gradient with an
/// ink game controller and a single ember button.
///
/// Same geometry as `branding/generate.py` (1024 grid), painted in code so it
/// stays sharp at any size and matches the launcher icons exactly.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CustomPaint(painter: _MarkPainter()),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();

  static const _top = Color(0xFFEAFF7A);
  static const _bottom = Color(0xFF92CC00);
  static const _body = Color(0xFF17191C);
  static const _cut = Color(0xFFB2E41E);
  static const _shadow = Color(0xFF263C00);

  // Composition offsets from the generator.
  static const _dy = -24.0;
  static const _scale = 1.12;

  static Path _squircle(double s) {
    const n = 5.0;
    final a = s / 2;
    final path = Path();
    for (var i = 0; i <= 96; i++) {
      final t = 2 * math.pi * i / 96;
      final ct = math.cos(t), st = math.sin(t);
      final x = a + a * ct.sign * math.pow(ct.abs(), 2 / n);
      final y = a + a * st.sign * math.pow(st.abs(), 2 / n);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final tile = _squircle(s);
    canvas.drawPath(
      tile,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment(0.3, 1), colors: [_top, _bottom]).createShader(Offset.zero & size),
    );
    canvas.save();
    canvas.clipPath(tile);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.55],
          colors: [Colors.white.withValues(alpha: 0.24), Colors.white.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );

    // Map the 1024 grid (with the generator's offset and scale) to this canvas.
    final k = s / 1024;
    Offset p(double x, double y) => Offset((512 + (x - 512) * _scale) * k, (512 + (y + _dy - 512) * _scale) * k);
    double d(double v) => v * _scale * k;
    RRect rr(double x1, double y1, double x2, double y2, double r) => RRect.fromRectAndRadius(Rect.fromPoints(p(x1, y1), p(x2, y2)), Radius.circular(d(r)));

    Path silhouette(double dy) => Path()
      ..addRRect(rr(196, 372 + dy, 828, 598 + dy, 113))
      ..addOval(Rect.fromCircle(center: p(318, 592 + dy), radius: d(128)))
      ..addOval(Rect.fromCircle(center: p(706, 592 + dy), radius: d(128)));

    if (s >= 24) {
      canvas.drawPath(
        silhouette(16),
        Paint()
          ..color = _shadow.withValues(alpha: 0.42)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, d(18)),
      );
    }
    canvas.drawPath(silhouette(16), Paint()..color = Colors.black);
    canvas.drawPath(silhouette(0), Paint()..color = _body);

    final cut = Paint()..color = _cut;
    canvas.drawRRect(rr(260, 461, 400, 511, 13), cut);
    canvas.drawRRect(rr(305, 416, 355, 556, 13), cut);
    canvas.drawCircle(p(694, 436), d(27), cut);
    canvas.drawCircle(p(644, 486), d(27), cut);
    canvas.drawCircle(p(694, 536), d(27), cut);
    canvas.drawCircle(p(744, 486), d(27), Paint()..color = AppColors.ember);
    if (s >= 32) {
      canvas.drawRRect(rr(466, 446, 500, 466, 10), cut);
      canvas.drawRRect(rr(524, 446, 558, 466, 10), cut);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

/// Mark + "SOSIDE" (house) over "KANGE" (product), as in the generated logos.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 36, this.showMark = true});

  final double height;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[BrandMark(size: height), SizedBox(width: height * 0.3)],
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SOSIDE',
              style: TextStyle(
                fontFamily: AppType.display,
                fontWeight: FontWeight.w700,
                fontSize: height * 0.46,
                letterSpacing: -0.4,
                color: AppColors.text,
                height: 1,
              ),
            ),
            SizedBox(height: height * 0.08),
            Text(
              'KANGE',
              style: TextStyle(
                fontFamily: AppType.display,
                fontWeight: FontWeight.w500,
                fontSize: height * 0.26,
                letterSpacing: height * 0.11,
                color: AppColors.volt,
                height: 1,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
