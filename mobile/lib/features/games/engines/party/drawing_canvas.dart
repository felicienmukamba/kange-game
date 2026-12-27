import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// A stroke in normalised coordinates (0..1), so every screen size draws the same picture.
class Stroke {
  const Stroke(this.points, this.color, this.width);

  final List<Offset> points;
  final int color;
  final double width;

  /// Compact wire format: flat list of coordinates rounded to 3 decimals.
  List<double> flatPoints() => [
    for (final p in points) ...[(p.dx * 1000).round() / 1000, (p.dy * 1000).round() / 1000],
  ];

  static List<Offset> parsePoints(List<dynamic> flat) {
    final pts = <Offset>[];
    for (var i = 0; i + 1 < flat.length; i += 2) {
      final x = flat[i], y = flat[i + 1];
      if (x is num && y is num) pts.add(Offset(x.toDouble().clamp(0, 1), y.toDouble().clamp(0, 1)));
    }
    return pts;
  }
}

const drawingPalette = [0xFFFFFFFF, 0xFFEF4444, 0xFF22C55E, 0xFF3B82F6, 0xFFFBBF24, 0xFFE879F9, 0xFF000000];

/// Paints [strokes] plus the stroke in progress. Interactive when [onStroke] is set.
class DrawingCanvas extends StatefulWidget {
  const DrawingCanvas({super.key, required this.strokes, this.onStroke, this.color = 0xFFFFFFFF, this.width = 4});

  final List<Stroke> strokes;

  /// Called with each finished stroke (or a long stroke's chunk).
  final ValueChanged<Stroke>? onStroke;
  final int color;
  final double width;

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  final ValueNotifier<List<Offset>> _current = ValueNotifier([]);
  static const _chunk = 40;

  void _flush({bool keepLast = false}) {
    final pts = _current.value;
    if (pts.length < 2) return;
    widget.onStroke?.call(Stroke(List.of(pts), widget.color, widget.width));
    // Continue the line from the last point so chunks join seamlessly.
    _current.value = keepLast ? [pts.last] : [];
  }

  @override
  void dispose() {
    _current.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        Offset norm(Offset p) => Offset((p.dx / size.width).clamp(0, 1), (p.dy / size.height).clamp(0, 1));
        return ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: GestureDetector(
            onPanStart: widget.onStroke == null ? null : (d) => _current.value = [norm(d.localPosition)],
            onPanUpdate: widget.onStroke == null
                ? null
                : (d) {
                    _current.value = [..._current.value, norm(d.localPosition)];
                    if (_current.value.length >= _chunk) _flush(keepLast: true);
                  },
            onPanEnd: widget.onStroke == null ? null : (_) => _flush(),
            child: RepaintBoundary(
              child: CustomPaint(size: size, painter: _StrokesPainter(widget.strokes, _current, widget.color, widget.width)),
            ),
          ),
        );
      },
    );
  }
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter(this.strokes, this.current, this.color, this.width) : super(repaint: current);

  final List<Stroke> strokes;
  final ValueNotifier<List<Offset>> current;
  final int color;
  final double width;

  void _draw(Canvas canvas, Size size, List<Offset> pts, int color, double width) {
    if (pts.isEmpty) return;
    final paint = Paint()
      ..color = Color(color)
      ..strokeWidth = width * size.shortestSide / 300
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(pts.first.dx * size.width, pts.first.dy * size.height);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx * size.width, p.dy * size.height);
    }
    if (pts.length == 1) {
      canvas.drawCircle(Offset(pts.first.dx * size.width, pts.first.dy * size.height), paint.strokeWidth / 2, paint..style = PaintingStyle.fill);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.surfaceHigh);
    for (final s in strokes) {
      _draw(canvas, size, s.points, s.color, s.width);
    }
    _draw(canvas, size, current.value, color, width);
  }

  @override
  bool shouldRepaint(_StrokesPainter old) => old.strokes != strokes || old.color != color;
}

/// Colour + brush toolbar.
class DrawingToolbar extends StatelessWidget {
  const DrawingToolbar({super.key, required this.color, required this.onColor, required this.width, required this.onWidth, this.onClear, this.onUndo});

  final int color;
  final ValueChanged<int> onColor;
  final double width;
  final ValueChanged<double> onWidth;
  final VoidCallback? onClear;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final c in drawingPalette)
            GestureDetector(
              onTap: () => onColor(c),
              child: Container(
                width: 34,
                height: 34,
                margin: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: c == color ? AppColors.volt : AppColors.line, width: c == color ? 3 : 1),
                ),
              ),
            ),
          for (final w in const [3.0, 6.0, 12.0])
            IconButton(
              onPressed: () => onWidth(w),
              icon: Icon(Icons.circle, size: 8 + w, color: w == width ? AppColors.volt : AppColors.textMuted),
            ),
          if (onUndo != null) IconButton(onPressed: onUndo, icon: const Icon(Icons.undo)),
          if (onClear != null) IconButton(onPressed: onClear, icon: const Icon(Icons.delete_outline)),
        ],
      ),
    );
  }
}
