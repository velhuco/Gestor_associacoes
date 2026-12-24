import 'package:material_ui/material_ui.dart';

import '../../auth/pattern_store.dart';

/// A 3×3 grid of dots to draw an unlock pattern on, as on Android's own lock screen.
/// Dots are numbered 0–8 by row. Lifting the finger hands the joined dots to [onDone].
class PatternPad extends StatefulWidget {
  const PatternPad({super.key, required this.onDone, this.errors = 0, this.enabled = true});
  final ValueChanged<List<int>> onDone;

  /// Raise it after a wrong pattern: the dots flash in the error colour until the next touch.
  final int errors;
  final bool enabled;

  @override
  State<PatternPad> createState() => _PatternPadState();
}

class _PatternPadState extends State<PatternPad> {
  final _dots = <int>[];
  Offset? _finger;
  bool _showError = false;

  @override
  void didUpdateWidget(PatternPad old) {
    super.didUpdateWidget(old);
    if (widget.errors != old.errors) _showError = true;
  }

  static Offset _centre(int dot, double side) => Offset((dot % 3 + 0.5) * side / 3, (dot ~/ 3 + 0.5) * side / 3);

  int? _hit(Offset p, double side) {
    for (var d = 0; d < 9; d++) {
      if ((p - _centre(d, side)).distance <= side / 9) return d;
    }
    return null;
  }

  void _touch(Offset p, double side) {
    final d = _hit(p, side);
    if (d != null && !_dots.contains(d)) {
      if (_dots.isNotEmpty) {
        final mid = dotBetween(_dots.last, d);
        if (mid != null && !_dots.contains(mid)) _dots.add(mid);
      }
      _dots.add(d);
    }
    _finger = p;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, box) {
      final side = box.maxWidth.isFinite ? (box.maxWidth < 300 ? box.maxWidth : 300.0) : 300.0;
      return Semantics(
        label: 'Grelha do padrão de desbloqueio',
        child: SizedBox.square(
          dimension: side,
          child: GestureDetector(
            key: const Key('pattern-pad'),
            onPanStart: widget.enabled
                ? (e) => setState(() {
                      _dots.clear();
                      _showError = false;
                      _touch(e.localPosition, side);
                    })
                : null,
            onPanUpdate: widget.enabled ? (e) => setState(() => _touch(e.localPosition, side)) : null,
            onPanEnd: widget.enabled
                ? (_) {
                    final dots = List<int>.of(_dots);
                    setState(() => _finger = null); // the dots stay drawn until the next touch
                    if (dots.isNotEmpty) widget.onDone(dots);
                  }
                : null,
            child: CustomPaint(
              painter: _PatternPainter(
                dots: List.of(_dots),
                finger: _finger,
                colour: _showError ? scheme.error : scheme.primary,
                idle: scheme.onSurfaceVariant,
                centre: (d) => _centre(d, side),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _PatternPainter extends CustomPainter {
  _PatternPainter({required this.dots, required this.finger, required this.colour, required this.idle, required this.centre});
  final List<int> dots;
  final Offset? finger;
  final Color colour, idle;
  final Offset Function(int) centre;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = colour.withValues(alpha: 0.6)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (dots.isNotEmpty) {
      final path = Path()..moveTo(centre(dots.first).dx, centre(dots.first).dy);
      for (final d in dots.skip(1)) {
        path.lineTo(centre(d).dx, centre(d).dy);
      }
      if (finger != null) path.lineTo(finger!.dx, finger!.dy);
      canvas.drawPath(path, line);
    }
    for (var d = 0; d < 9; d++) {
      final on = dots.contains(d);
      canvas.drawCircle(centre(d), on ? 12 : 8, Paint()..color = on ? colour : idle);
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => true;
}
