import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/core/data/price_history.dart';

/// A value's history in a line the height of a row: steps for prices set on a
/// day, a line for a rate. It draws itself once.
class Sparkline extends StatefulWidget {
  const Sparkline({
    required this.points,
    this.steps = false,
    this.until,
    this.color,
    this.height = 28,
    this.stroke = 2,
    this.dot = true,
    this.area = false,
    this.drawing,
    super.key,
  });

  /// Oldest first.
  final List<PricePoint> points;
  final bool steps;

  /// The day the last of the [steps] runs to, when later than the last point.
  final DateTime? until;
  final Color? color;
  final double height;
  final double stroke;

  /// Mark the latest value.
  final bool dot;

  /// Tint the area under the line.
  final bool area;

  /// Draws the line as it runs from 0 to 1, for lines that draw together.
  final Animation<double>? drawing;

  @override
  State<Sparkline> createState() => _SparklineState();
}

class _SparklineState extends State<Sparkline>
    with SingleTickerProviderStateMixin {
  AnimationController? _own;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.drawing == null && _own == null) {
      _own = AnimationController(vsync: this, duration: Motion.draw)
        ..run(context);
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: widget.height,
      child: widget.points.length < 2
          ? null
          : CustomPaint(
              size: Size.infinite,
              painter: _SparkPainter(
                points: widget.points,
                steps: widget.steps,
                until: widget.until,
                color: widget.color ?? colors.primary,
                stroke: widget.stroke,
                dotRing: widget.dot ? colors.surfaceContainerLowest : null,
                area: widget.area,
                drawing: widget.drawing ?? _own ?? kAlwaysCompleteAnimation,
              ),
            ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.points,
    required this.steps,
    required this.until,
    required this.color,
    required this.stroke,
    required this.dotRing,
    required this.area,
    required this.drawing,
  }) : super(repaint: drawing);

  final List<PricePoint> points;
  final bool steps;
  final DateTime? until;
  final Color color;
  final double stroke;

  /// Around the dot on the latest value; no dot without it.
  final Color? dotRing;
  final bool area;
  final Animation<double> drawing;

  /// Room for the end dot.
  static const _pad = 4.0;

  /// The whole line, kept while it draws itself.
  Path? _line;
  Size? _lineSize;

  Path _lineFor(Size size) {
    if (_line case final line? when _lineSize == size) {
      return line;
    }
    final first = points.first.day;
    final lastPoint = points.last.day;
    final last = steps && until != null && until!.isAfter(lastPoint)
        ? until!
        : lastPoint;
    final span = math.max(1, last.difference(first).inHours);
    final values = [for (final point in points) point.value];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final width = size.width - _pad * 2;
    final height = size.height - _pad * 2;
    double x(DateTime day) =>
        _pad + day.difference(first).inHours / span * width;
    double y(double value) => high == low
        ? _pad + height / 2
        : _pad + (high - value) / (high - low) * height;

    final line = Path();
    for (final (index, point) in points.indexed) {
      final at = Offset(x(point.day), y(point.value));
      if (index == 0) {
        line.moveTo(at.dx, at.dy);
      } else if (steps) {
        line
          ..lineTo(at.dx, y(points[index - 1].value))
          ..lineTo(at.dx, at.dy);
      } else {
        line.lineTo(at.dx, at.dy);
      }
    }
    if (steps) {
      line.lineTo(x(last), y(points.last.value));
    }
    _lineSize = size;
    return _line = line;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final progress = Motion.enter.transform(drawing.value);
    if (progress == 0) {
      return;
    }
    final line = _lineFor(size);
    final drawn = progress >= 1 ? line : _part(line, progress);
    final end = _end(drawn);
    if (area && end != null) {
      final fill = Path.from(drawn)
        ..lineTo(end.dx, size.height)
        ..lineTo(_pad, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }
    canvas.drawPath(
      drawn,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    if ((dotRing, end) case (final ring?, final end?)) {
      canvas
        ..drawCircle(end, 4, Paint()..color = ring)
        ..drawCircle(end, 2.75, Paint()..color = color);
    }
  }

  /// The first [fraction] of [path]'s length.
  static Path _part(Path path, double fraction) {
    final out = Path();
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (sum, metric) => sum + metric.length);
    var left = total * fraction;
    for (final metric in metrics) {
      final take = math.min(left, metric.length);
      out.addPath(metric.extractPath(0, take), Offset.zero);
      left -= take;
      if (left <= 0) {
        break;
      }
    }
    return out;
  }

  /// Where [path] ends.
  static Offset? _end(Path path) {
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) {
      return null;
    }
    final metric = metrics.last;
    return metric.getTangentForOffset(metric.length)?.position;
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      !listEquals(old.points, points) ||
      old.color != color ||
      old.until != until ||
      old.drawing.value != drawing.value;
}
