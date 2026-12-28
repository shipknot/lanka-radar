import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:lanka_radar/app/motion.dart';

/// A page's rows arriving under a tab's top: they fade in as they slide over
/// from one side, [from] pixels away.
class SliverTurn extends StatelessWidget {
  const SliverTurn({
    required this.turn,
    required this.from,
    required this.sliver,
    super.key,
  });

  /// Runs from 0 to 1 as the page arrives.
  final Animation<double> turn;

  /// To the right of its place, or to the left when negative.
  final double from;
  final Widget sliver;

  @override
  Widget build(BuildContext context) => SliverFadeTransition(
    opacity: turn,
    sliver: _SliverShift(turn: turn, from: from, child: sliver),
  );
}

class _SliverShift extends SingleChildRenderObjectWidget {
  const _SliverShift({
    required this.turn,
    required this.from,
    required super.child,
  });

  final Animation<double> turn;
  final double from;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSliverShift(turn, from);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliverShift renderObject,
  ) => renderObject
    ..turn = turn
    ..from = from;
}

class _RenderSliverShift extends RenderProxySliver {
  _RenderSliverShift(this._turn, this._from);

  Animation<double> _turn;
  set turn(Animation<double> value) {
    if (value == _turn) {
      return;
    }
    if (attached) {
      _turn.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _turn = value;
    markNeedsPaint();
  }

  double _from;
  set from(double value) {
    if (value != _from) {
      _from = value;
      markNeedsPaint();
    }
  }

  double get _shift => _from * (1 - Motion.enter.transform(_turn.value));

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _turn.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _turn.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset.translate(_shift, 0));

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    transform.translateByDouble(_shift, 0, 0, 1);
    super.applyPaintTransform(child, transform);
  }
}
