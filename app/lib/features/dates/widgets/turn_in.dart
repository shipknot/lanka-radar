import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';

/// What [SliverTurn] does for rows, for a box: it fades in as it slides over
/// from one side, [from] pixels away.
class TurnIn extends StatelessWidget {
  const TurnIn({
    required this.turn,
    required this.from,
    required this.child,
    super.key,
  });

  /// Runs from 0 to 1 as it arrives.
  final Animation<double> turn;

  /// To the right of its place, or to the left when negative.
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: turn,
    child: MatrixTransition(
      animation: turn,
      onTransform: (value) => Matrix4.translationValues(
        from * (1 - Motion.enter.transform(value)),
        0,
        0,
      ),
      child: child,
    ),
  );
}
