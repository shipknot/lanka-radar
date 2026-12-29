import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';

/// How many days are left, in a ring that empties as they go, or that it is
/// the last. It starts full and runs down to where it is.
class DaysRing extends StatelessWidget {
  const DaysRing({
    required this.days,
    required this.share,
    this.color,
    this.size = 74,
    super.key,
  });

  /// 0 on the last day.
  final int days;

  /// How much of the time is left, 0 to 1.
  final double share;

  /// Orange without one, as a closing date is.
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final quiet = AppText.detail(context);
    return SizedBox.square(
      dimension: size,
      child: DrawIn(
        builder: (context, drawn) => CustomPaint(
          painter: _RingPainter(
            share: 1 - (1 - share.clamp(0.0, 1.0)) * drawn,
            color: color ?? colors.tertiary,
            track: colors.surfaceContainerHigh,
          ),
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (days == 0)
                    Text(
                      'Last day',
                      style: quiet.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    )
                  else ...[
                    Text(
                      '$days',
                      style: quiet.copyWith(
                        fontSize: 25,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                        fontFeatures: tabular,
                      ),
                    ),
                    Text(
                      days == 1 ? 'day' : 'days',
                      style: quiet.copyWith(fontSize: 12, height: 1.15),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.share,
    required this.color,
    required this.track,
  });

  static const _width = 6.0;

  final double share;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = (Offset.zero & size).deflate(_width / 2 + 2);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(ring, stroke..color = track)
      ..drawArc(
        ring,
        -math.pi / 2,
        2 * math.pi * share,
        false,
        stroke..color = color,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.share != share || old.color != color || old.track != track;
}
