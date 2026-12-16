import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// One value on a date.
class ChartPoint {
  const ChartPoint(this.date, this.value);
  final DateTime date;
  final double value;
}

/// Line chart of one metric over time: one dot per measurement, the latest labelled with [latestLabel].
/// Dates are spaced by time, not evenly. No chart package: a [CustomPainter].
class EvolutionChart extends StatelessWidget {
  const EvolutionChart({super.key, required this.points, required this.latestLabel, this.height = 160});
  final List<ChartPoint> points; // oldest first
  final String latestLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Gráfico de evolução, ${points.length} medições, última $latestLabel',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: EvolutionPainter(points, latestLabel)),
      ),
    );
  }
}

class EvolutionPainter extends CustomPainter {
  EvolutionPainter(this.points, this.latestLabel);
  final List<ChartPoint> points;
  final String latestLabel;

  /// Test hook: the dot centres drawn by the last [paint] call.
  List<Offset> drawnPoints = const [];

  static const _pad = EdgeInsets.fromLTRB(12, 26, 12, 12); // room above for the label

  /// Where each point goes in a canvas of [size].
  List<Offset> layout(Size size) {
    if (points.isEmpty) return const [];
    final area = _pad.deflateRect(Offset.zero & size);
    final t0 = points.first.date.millisecondsSinceEpoch.toDouble();
    final t1 = points.last.date.millisecondsSinceEpoch.toDouble();
    var lo = points.map((p) => p.value).reduce((a, b) => a < b ? a : b);
    var hi = points.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    return [
      for (final p in points)
        Offset(
          t1 == t0 ? area.center.dx : area.left + (p.date.millisecondsSinceEpoch - t0) / (t1 - t0) * area.width,
          area.bottom - (p.value - lo) / (hi - lo) * area.height,
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pts = layout(size);
    drawnPoints = pts;
    final grid = Paint()
      ..color = Brand.line
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1), grid);
    if (pts.isEmpty) return;

    final line = Paint()
      ..color = Brand.accentDark
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    if (pts.length > 1) canvas.drawPath(Path()..addPolygon(pts, false), line);

    final dot = Paint()..color = Brand.accentDark;
    final hole = Paint()..color = Colors.white;
    for (final p in pts) {
      canvas.drawCircle(p, 4, dot);
      canvas.drawCircle(p, 2, hole);
    }
    final last = pts.last;
    canvas.drawCircle(last, 5.5, dot);

    final tp = TextPainter(
      text: TextSpan(text: latestLabel, style: const TextStyle(color: Brand.ink, fontSize: 13, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    final x = (last.dx - tp.width / 2).clamp(0.0, (size.width - tp.width).clamp(0.0, double.infinity));
    tp.paint(canvas, Offset(x, (last.dy - tp.height - 8).clamp(0.0, size.height)));
  }

  @override
  bool shouldRepaint(EvolutionPainter old) => old.latestLabel != latestLabel || !_samePoints(old.points, points);

  static bool _samePoints(List<ChartPoint> a, List<ChartPoint> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].date != b[i].date || a[i].value != b[i].value) return false;
    }
    return true;
  }
}
