import 'package:flutter/material.dart';

import '../theme/tena_theme.dart';

/// Évolution de la note sur 100, mois après mois.
class ScoreCurve extends StatelessWidget {
  final List<({DateTime month, int total})> history;
  const ScoreCurve({super.key, required this.history});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Évolution de la note : '
            '${history.map((h) => '${h.month.month}/${h.month.year} ${h.total}').join(', ')}',
        child: SizedBox(
          height: 80,
          width: double.infinity,
          child: CustomPaint(
              painter:
                  _Curve(history,
                  TenaColors.accent2 ?? Theme.of(context).colorScheme.primary)),
        ),
      );
}

class _Curve extends CustomPainter {
  final List<({DateTime month, int total})> history;
  final Color color;
  _Curve(this.history, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (history.length < 2) return;
    final points = [
      for (var i = 0; i < history.length; i++)
        Offset(4 + (size.width - 8) * i / (history.length - 1),
            size.height - 4 - (size.height - 8) * history[i].total / 100)
    ];
    final line = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(Path()..addPolygon(points, false), line);
    for (final p in points) {
      canvas.drawCircle(p, 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Curve old) =>
      old.history != history || old.color != color;
}
