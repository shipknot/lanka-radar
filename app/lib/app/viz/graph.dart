import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/numbers.dart';

/// A price's line over its last days, from 0 (its lowest) to 1 (its highest).
/// Every line has as many [levels] at even steps of time, so one can glide into
/// another.
@immutable
final class GraphShape {
  const GraphShape._({
    required this.points,
    required this.steps,
    required this.levels,
    required this.low,
    required this.high,
    required this.end,
  });

  factory GraphShape(
    List<PricePoint> points, {
    required int days,
    required DateTime today,
    bool steps = false,
  }) {
    final last = points.last.day;
    final end = steps && today.isAfter(last) ? today : last;
    final shown = since(points, DateTime(end.year, end.month, end.day - days));
    final values = [for (final point in shown) point.value];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = math.max(1, daysBetween(shown.first.day, end));
    double level(double value) =>
        high == low ? 0.5 : (value - low) / (high - low);
    double day(int index) =>
        daysBetween(shown.first.day, shown[index].day).toDouble();

    final levels = List<double>.filled(samples, 0);
    var at = 0;
    for (var sample = 0; sample < samples; sample++) {
      final time = span * sample / (samples - 1);
      while (at < shown.length - 1 && day(at + 1) <= time) {
        at++;
      }
      final value = shown[at].value;
      levels[sample] = steps || at == shown.length - 1
          ? level(value)
          : level(
              value +
                  (shown[at + 1].value - value) *
                      (time - day(at)) /
                      (day(at + 1) - day(at)),
            );
    }
    return GraphShape._(
      points: shown,
      steps: steps,
      levels: levels,
      low: low,
      high: high,
      end: end,
    );
  }

  static const samples = 240;

  /// The points on it, oldest first, starting with the price in force then.
  final List<PricePoint> points;

  /// Each price holds until the next one.
  final bool steps;
  final List<double> levels;
  final double low;
  final double high;
  final DateTime end;

  bool get flat => high == low;

  /// A single day of a price that moves daily: a dot, not a line.
  bool get lone => !steps && points.length < 2;

  int get _span => math.max(1, daysBetween(points.first.day, end));

  /// Where [day] is across the graph, from 0 to 1.
  double placeOf(DateTime day) => daysBetween(points.first.day, day) / _span;

  double levelOf(double value) => flat ? 0.5 : (value - low) / (high - low);

  PricePoint get highest => points.firstWhere((point) => point.value == high);
  PricePoint get lowest => points.firstWhere((point) => point.value == low);

  /// The price at [place]: in steps the one in force that day, on a line the
  /// nearest day with one.
  PricePoint at(double place) {
    final days = place.clamp(0.0, 1.0) * _span;
    if (steps) {
      final first = points.first.day;
      final day = DateTime(first.year, first.month, first.day + days.floor());
      return PricePoint(
        day,
        points.lastWhere((point) => !point.day.isAfter(day)).value,
      );
    }
    return points.reduce(
      (a, b) =>
          (daysBetween(points.first.day, b.day) - days).abs() <
              (daysBetween(points.first.day, a.day) - days).abs()
          ? b
          : a,
    );
  }
}

/// A price over its last [days], large. It draws itself once, glides into
/// another price or length of time, and tells the day and the price under a
/// finger that slides across it or rests on it.
class PriceGraph extends StatefulWidget {
  const PriceGraph({
    required this.points,
    required this.days,
    required this.today,
    this.steps = false,
    this.height = 176,
    super.key,
  });

  /// Oldest first; at least one.
  final List<PricePoint> points;

  /// Each price holds until the next one, and the last one until today.
  final bool steps;
  final int days;
  final DateTime today;
  final double height;

  @override
  State<PriceGraph> createState() => _PriceGraphState();
}

class _PriceGraphState extends State<PriceGraph> with TickerProviderStateMixin {
  /// How long a finger rests before it reads the graph instead of scrolling.
  static const _rest = Duration(milliseconds: 180);

  /// A tick is felt on each day passed only while there are few enough to
  /// tell apart.
  static const _ticked = 40;

  late final _drawn = AnimationController(vsync: this, duration: Motion.trace);
  late final _glide = AnimationController(
    vsync: this,
    duration: Motion.morph,
    value: 1,
  );
  late final _touch = AnimationController(vsync: this, duration: Motion.short);

  /// The price under the finger; the last one while its reading fades out.
  final _read = ValueNotifier<PricePoint?>(null);

  late GraphShape _shape = _shapeNow();
  late List<double> _from = _shape.levels;

  GraphShape _shapeNow() => GraphShape(
    widget.points,
    steps: widget.steps,
    days: widget.days,
    today: widget.today,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_drawn.isDismissed) {
      _drawn.run(context);
    }
  }

  @override
  void didUpdateWidget(PriceGraph old) {
    super.didUpdateWidget(old);
    if (old.days == widget.days &&
        old.steps == widget.steps &&
        old.today == widget.today &&
        listEquals(old.points, widget.points)) {
      return;
    }
    _from = _levelsNow();
    _shape = _shapeNow();
    _read.value = null;
    _touch.value = 0;
    _glide
      ..value = 0
      ..run(context);
  }

  @override
  void dispose() {
    _drawn.dispose();
    _glide.dispose();
    _touch.dispose();
    _read.dispose();
    super.dispose();
  }

  /// The line as it stands, part of the way through a glide too.
  List<double> _levelsNow() => _GraphPainter.between(
    _from,
    _shape.levels,
    Motion.enter.transform(_glide.value),
  );

  void _show(double dx, double width) {
    final reading = _touch.isForwardOrCompleted;
    final before = reading ? _read.value : null;
    final now = _shape.at(dx / (width - _GraphPainter.right));
    final passed = _shape.steps
        ? before?.value != now.value
        : before != now && _shape.points.length <= _ticked;
    if (before != null && passed) {
      unawaited(HapticFeedback.selectionClick());
    }
    _read.value = now;
    if (!reading) {
      _touch.run(context);
    }
  }

  void _leave() {
    if (_touch.isDismissed) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _touch.value = 0;
    } else {
      unawaited(_touch.reverse());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = AppText.detail(context).copyWith(fontFeatures: tabular);
    final painter = _GraphPainter(
      shape: _shape,
      from: _from,
      drawn: _drawn,
      glide: _glide,
      touch: _touch,
      read: _read,
      today: widget.today,
      color: colors.primary,
      glow: colors.brightness == Brightness.dark ? 0.22 : 0.13,
      page: colors.surface,
      quiet: colors.outline,
      label: label,
      value: label.copyWith(
        color: colors.onSurface,
        fontWeight: FontWeight.w600,
      ),
      scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
    );
    return Semantics(
      label: _spoken,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return RawGestureDetector(
            // Sideways, or after a rest, so the page still scrolls over it.
            gestures: {
              HorizontalDragGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    HorizontalDragGestureRecognizer
                  >(
                    HorizontalDragGestureRecognizer.new,
                    (drag) => drag
                      ..onStart = ((at) => _show(at.localPosition.dx, width))
                      ..onUpdate = ((at) => _show(at.localPosition.dx, width))
                      ..onEnd = ((_) => _leave())
                      ..onCancel = _leave,
                  ),
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(duration: _rest),
                    (hold) => hold
                      ..onLongPressStart = ((at) =>
                          _show(at.localPosition.dx, width))
                      ..onLongPressMoveUpdate = ((at) =>
                          _show(at.localPosition.dx, width))
                      ..onLongPressUp = _leave
                      ..onLongPressCancel = _leave,
                  ),
            },
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(width, widget.height),
                painter: painter,
              ),
            ),
          );
        },
      ),
    );
  }

  /// The graph for a screen reader.
  String get _spoken {
    final GraphShape(:points, :highest, :lowest, :flat) = _shape;
    String on(PricePoint point) =>
        '${amount(point.value)} on ${cardDate(point.day, today: widget.today)}';
    return flat
        ? '${amount(points.last.value)} since '
              '${cardDate(points.first.day, today: widget.today)}'
        : 'Highest ${on(highest)}, lowest ${on(lowest)}';
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.shape,
    required this.from,
    required this.drawn,
    required this.glide,
    required this.touch,
    required this.read,
    required this.today,
    required this.color,
    required this.glow,
    required this.page,
    required this.quiet,
    required this.label,
    required this.value,
    required this.scaler,
  }) : super(repaint: Listenable.merge([drawn, glide, touch, read]));

  /// Room for the last day's dot, and over and under the line for the labels.
  static const right = 24.0;
  static const _above = 30.0;
  static const _below = 24.0;

  /// How near the screen's edges a label may come.
  static const _edge = 16.0;

  final GraphShape shape;

  /// The levels it glides from.
  final List<double> from;
  final Animation<double> drawn;
  final Animation<double> glide;
  final Animation<double> touch;
  final ValueListenable<PricePoint?> read;
  final DateTime today;
  final Color color;

  /// How strong the tint under the line starts.
  final double glow;
  final Color page;
  final Color quiet;
  final TextStyle label;
  final TextStyle value;
  final TextScaler scaler;

  static List<double> between(List<double> from, List<double> to, double t) =>
      t >= 1
      ? to
      : [
          for (var index = 0; index < to.length; index++)
            from[index] + (to[index] - from[index]) * t,
        ];

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width - right;
    double y(double level) =>
        _above + (1 - level) * (size.height - _above - _below);
    final glided = Motion.enter.transform(glide.value);
    final levels = between(from, shape.levels, glided);
    final trace = Curves.easeInOutCubic.transform(drawn.value);
    // The dot and the labels arrive with the end of the line.
    final arrived = ((trace - 0.85) / 0.15).clamp(0.0, 1.0);

    if (!shape.lone) {
      final line = Path()..moveTo(0, y(levels.first));
      for (var sample = 1; sample < levels.length; sample++) {
        final x = width * sample / (levels.length - 1);
        if (shape.steps && levels[sample] != levels[sample - 1]) {
          line.lineTo(x, y(levels[sample - 1]));
        }
        line.lineTo(x, y(levels[sample]));
      }
      final area = Path.from(line)
        ..lineTo(width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTWH(0, 0, width * trace + right * arrived, size.height),
        )
        ..drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: glow),
                color.withValues(alpha: 0),
              ],
            ).createShader(Offset.zero & size),
        )
        ..drawPath(
          line,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeJoin = StrokeJoin.round,
        )
        ..restore();
    }

    final still = arrived * (1 - touch.value);
    _dot(canvas, Offset(width, y(levels.last)), still);
    // The last price is told above the graph, large.
    final last = shape.points.last.value;
    if (shape.high != last) {
      _mark(canvas, size, shape.highest, y(1) - 9, still * glided, over: true);
    }
    if (shape.low != last) {
      _mark(canvas, size, shape.lowest, y(0) + 7, still * glided);
    }
    if (read.value case final point? when touch.value > 0) {
      final at = Offset(
        width * shape.placeOf(point.day),
        y(shape.levelOf(point.value)),
      );
      _reading(canvas, size, at, point);
    }
  }

  /// The highest or lowest price and its day, at [top] (or ending there), over
  /// the start of its step or the middle of its peak.
  void _mark(
    Canvas canvas,
    Size size,
    PricePoint point,
    double top,
    double strength, {
    bool over = false,
  }) {
    if (strength == 0) {
      return;
    }
    final text = _text([
      TextSpan(
        text: '${amount(point.value)}, ${cardDate(point.day, today: today)}',
        style: _faded(label, strength),
      ),
    ]);
    final x = (size.width - right) * shape.placeOf(point.day);
    text
      ..paint(
        canvas,
        Offset(
          _within(size, shape.steps ? x : x - text.width / 2, text.width),
          over ? top - text.height : top,
        ),
      )
      ..dispose();
  }

  void _reading(Canvas canvas, Size size, Offset at, PricePoint point) {
    final strength = touch.value;
    final text = _text([
      TextSpan(
        text: '${cardDate(point.day, today: today)}  ',
        style: _faded(label, strength),
      ),
      TextSpan(text: amount(point.value), style: _faded(value, strength)),
    ]);
    final guide = Paint()
      ..color = quiet.withValues(alpha: 0.8 * strength)
      ..strokeWidth = 1;
    for (var top = text.height + 6; top < size.height; top += 7) {
      canvas.drawLine(Offset(at.dx, top), Offset(at.dx, top + 3), guide);
    }
    _dot(canvas, at, strength);
    text
      ..paint(
        canvas,
        Offset(_within(size, at.dx - text.width / 2, text.width), 0),
      )
      ..dispose();
  }

  void _dot(Canvas canvas, Offset at, double strength) {
    if (strength == 0) {
      return;
    }
    canvas
      ..drawCircle(
        at,
        12,
        Paint()..color = color.withValues(alpha: 0.16 * strength),
      )
      ..drawCircle(at, 6.5, Paint()..color = page.withValues(alpha: strength))
      ..drawCircle(at, 4.5, Paint()..color = color.withValues(alpha: strength));
  }

  TextPainter _text(List<TextSpan> spans) => TextPainter(
    text: TextSpan(children: spans),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  static TextStyle _faded(TextStyle style, double strength) =>
      style.copyWith(color: style.color!.withValues(alpha: strength));

  static double _within(Size size, double left, double width) =>
      left.clamp(_edge, math.max(_edge, size.width - _edge - width));

  @override
  bool shouldRepaint(_GraphPainter old) =>
      old.shape != shape ||
      old.color != color ||
      old.label != label ||
      old.scaler != scaler;
}
