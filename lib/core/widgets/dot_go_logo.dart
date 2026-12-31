import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Wordmark with the app's mark: two dots joined by a dashed lane line.
class DotGoLogo extends StatelessWidget {
  const DotGoLogo({super.key, this.color = Colors.white, this.size = 44});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Dot Go',
            style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w700, letterSpacing: -size * 0.03)),
        SizedBox(height: size * 0.12),
        SizedBox(
          width: size * 3.1,
          height: size * 0.34,
          child: CustomPaint(painter: LanePainter(dash: AppColors.accent, start: color, end: AppColors.accent)),
        ),
      ],
    );
  }
}

/// A start ring, a dashed lane and an end dot. Used in the logo and on routes.
class LanePainter extends CustomPainter {
  const LanePainter({required this.dash, required this.start, required this.end, this.vertical = false});

  final Color dash;
  final Color start;
  final Color end;
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final thick = vertical ? size.width : size.height;
    final length = vertical ? size.height : size.width;
    final r = thick / 2;
    Offset at(double along) => vertical ? Offset(r, along) : Offset(along, r);

    final ring = Paint()
      ..color = start
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.6;
    canvas.drawCircle(at(r), r * 0.7, ring);
    canvas.drawCircle(at(length - r), r, Paint()..color = end);

    final lane = Paint()
      ..color = dash
      ..strokeWidth = (r * 0.42).clamp(1.5, 6)
      ..strokeCap = StrokeCap.butt;
    final from = thick + r * 0.6, to = length - thick - r * 0.6;
    if (to <= from) return;
    final target = r * 2.2;
    // An odd number of equal pieces, so the lane starts and ends on a dash.
    var pieces = ((to - from) / target).round();
    if (pieces.isEven) pieces++;
    final step = (to - from) / pieces;
    for (var i = 0; i < pieces; i += 2) {
      canvas.drawLine(at(from + i * step), at(from + (i + 1) * step), lane);
    }
  }

  @override
  bool shouldRepaint(LanePainter old) =>
      old.dash != dash || old.start != start || old.end != end || old.vertical != vertical;
}
