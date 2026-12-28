import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';

/// A ring that fills toward something, with [child] in the middle. It fills
/// itself in once when first shown.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    required this.progress,
    required this.child,
    this.size = 48,
    this.stroke = 4,
    this.color,
    super.key,
  });

  /// 0 empty to 1 full.
  final double progress;
  final Widget child;
  final double size;
  final double stroke;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: DrawIn(
        builder: (context, drawn) => CustomPaint(
          painter: _RingPainter(
            progress: progress.clamp(0.0, 1.0) * drawn,
            color: color ?? colors.primary,
            track: colors.surfaceContainerHighest,
            stroke: stroke,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
    required this.stroke,
  });

  final double progress;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        progress * 2 * math.pi,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}
