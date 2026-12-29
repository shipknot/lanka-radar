import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_log.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/outages.dart';

/// The hours a place was without power on each of the last 30 days, a bar a
/// day, with their sum in words. A finger that slides across them or rests on
/// one reads its day.
class HoursWithoutPower extends StatefulWidget {
  const HoursWithoutPower({required this.log, required this.now, super.key});

  final PowerLog log;
  final DateTime now;

  @override
  State<HoursWithoutPower> createState() => _HoursWithoutPowerState();
}

class _HoursWithoutPowerState extends State<HoursWithoutPower>
    with TickerProviderStateMixin {
  /// How long a finger rests before it reads a day instead of scrolling.
  static const _rest = Duration(milliseconds: 180);

  late final _drawn = AnimationController(vsync: this, duration: Motion.draw);
  late final _touch = AnimationController(vsync: this, duration: Motion.short);

  /// The day under the finger; the last one while its reading fades out.
  final _read = ValueNotifier<int?>(null);

  late List<DayOff> _days = widget.log.lastDays(widget.now);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_drawn.isDismissed) {
      _drawn.run(context);
    }
  }

  @override
  void didUpdateWidget(HoursWithoutPower old) {
    super.didUpdateWidget(old);
    if (old.log != widget.log || old.now != widget.now) {
      _days = widget.log.lastDays(widget.now);
    }
  }

  @override
  void dispose() {
    _drawn.dispose();
    _touch.dispose();
    _read.dispose();
    super.dispose();
  }

  void _show(double dx, double width) {
    final day = (dx / width * _days.length).floor().clamp(0, _days.length - 1);
    final reading = _touch.isForwardOrCompleted;
    if (reading && _read.value != day) {
      unawaited(HapticFeedback.selectionClick());
    }
    _read.value = day;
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

  /// "6 hours in the last 30 days", or since when it counts while that is
  /// less, or on how many days the phone looked when it missed some.
  String get _sum {
    final total = _days.fold(
      Duration.zero,
      (sum, day) => sum + (day.off ?? Duration.zero),
    );
    final since = widget.log.since;
    final counted = math.min(daysBetween(since, widget.now) + 1, _days.length);
    if (counted == 1) {
      return total == Duration.zero
          ? 'counted from today'
          : '${hoursOff(total)} today';
    }
    final sum = total == Duration.zero ? 'none seen' : hoursOff(total);
    final checked = _days.where((day) => day.off != null).length;
    if (checked < counted) {
      return '$sum on ${checked == 1 ? '1 day' : '$checked days'} checked';
    }
    return counted < _days.length
        ? '$sum since ${longDate(since, today: widget.now)}'
        : '$sum in the last ${_days.length} days';
  }

  /// The bars for a screen reader.
  String get _spoken {
    final cuts = [
      for (final (:day, :off) in _days)
        if (off != null && off > Duration.zero)
          '${hoursOff(off)} on ${cardDate(day, today: widget.now)}',
    ];
    return cuts.isEmpty ? 'No cuts seen' : cuts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final label = AppText.detail(
      context,
    ).copyWith(fontSize: 12, fontFeatures: tabular);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading('Hours without power', note: _sum),
        Semantics(
          container: true,
          label: _spoken,
          image: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: pageMargin),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return RawGestureDetector(
                  excludeFromSemantics: true,
                  // Sideways, or after a rest, so the page still scrolls over
                  // it.
                  gestures: {
                    HorizontalDragGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          HorizontalDragGestureRecognizer
                        >(
                          HorizontalDragGestureRecognizer.new,
                          (drag) => drag
                            ..onStart = ((at) =>
                                _show(at.localPosition.dx, width))
                            ..onUpdate = ((at) =>
                                _show(at.localPosition.dx, width))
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
                      size: Size(width, _BarsPainter.heightOf(_days, scaler)),
                      painter: _BarsPainter(
                        days: _days,
                        drawn: _drawn,
                        touch: _touch,
                        read: _read,
                        today: widget.now,
                        color: colors.tertiary,
                        quiet: colors.surfaceContainerHigh,
                        label: label,
                        value: label.copyWith(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        scaler: scaler,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.days,
    required this.drawn,
    required this.touch,
    required this.read,
    required this.today,
    required this.color,
    required this.quiet,
    required this.label,
    required this.value,
    required this.scaler,
  }) : super(repaint: Listenable.merge([drawn, touch, read]));

  final List<DayOff> days;
  final Animation<double> drawn;
  final Animation<double> touch;
  final ValueListenable<int?> read;
  final DateTime today;
  final Color color;

  /// A day with power all day.
  final Color quiet;
  final TextStyle label;
  final TextStyle value;
  final TextScaler scaler;

  static const _tall = 62.0;
  static const _gap = 4.0;
  static const _least = 4.0;

  /// A cut's bar starts at this height, so a short one still shows, and is full
  /// at this many hours, or at the longest day's when that is more.
  static const _short = 10.0;
  static const _fullHours = 3.0;

  /// Room for the words over the bars, and for the days under them.
  static double _line(TextScaler scaler) => scaler.scale(12) * 1.25 + 6;

  /// Where the bars stand. Without a cut there is only a row of marks, with
  /// room for a finger.
  static double _floor(List<DayOff> days, TextScaler scaler) =>
      days.every((day) => _hours(day) == 0)
      ? 48 - _line(scaler)
      : _line(scaler) + _tall;

  static double heightOf(List<DayOff> days, TextScaler scaler) =>
      _floor(days, scaler) + _line(scaler);

  static double _hours(DayOff day) => (day.off ?? Duration.zero).inMinutes / 60;

  @override
  void paint(Canvas canvas, Size size) {
    final floor = _floor(days, scaler);
    final step = (size.width + _gap) / days.length;
    final longest = days.map(_hours).reduce(math.max);
    final full = math.max(_fullHours, longest);
    final reading = read.value;
    final paint = Paint();
    var top = floor;
    for (final (index, day) in days.indexed) {
      final hours = _hours(day);
      // From the left, each a little after the one before.
      final risen = Motion.enter.transform(
        ((drawn.value * 1.6 - index / days.length * 0.6)).clamp(0.0, 1.0),
      );
      final height = hours == 0
          ? _least
          : _short + (_tall - _short) * hours / full * risen;
      final base = hours > 0
          ? color
          : quiet.withValues(alpha: day.off == null ? 0.5 : 1);
      canvas.drawRRect(
        RRect.fromLTRBR(
          index * step,
          floor - height,
          index * step + step - _gap,
          floor,
          const Radius.circular(3),
        ),
        paint
          ..color = index == reading
              ? Color.lerp(base, hours > 0 ? color : label.color, touch.value)!
              : base.withValues(alpha: base.a * (1 - 0.55 * touch.value)),
      );
      if (hours == longest && hours > 0) {
        top = floor - height;
      }
    }

    double middle(int index) => index * step + (step - _gap) / 2;
    final still = (1 - touch.value) * drawn.value;
    if (longest > 0) {
      // How long the tallest bar is, which tells what the others are.
      final index = days.lastIndexWhere((day) => _hours(day) == longest);
      _text(
        canvas,
        size,
        [
          TextSpan(
            text: hoursOff(days[index].off!),
            style: _faded(value, still),
          ),
        ],
        middle(index),
        bottom: top - 3,
      );
    }
    final last = days.length - 1;
    _text(
      canvas,
      size,
      [
        TextSpan(
          text: cardDate(days.first.day, today: today),
          style: _faded(label, still),
        ),
      ],
      0,
      top: floor + 6,
    );
    _text(
      canvas,
      size,
      [TextSpan(text: 'Today', style: _faded(label, still))],
      middle(last),
      top: floor + 6,
    );
    if (reading != null && touch.value > 0) {
      final (:day, :off) = days[reading];
      _text(
        canvas,
        size,
        [
          TextSpan(
            text: '${weekdayDate(day)}  ',
            style: _faded(label, touch.value),
          ),
          TextSpan(
            text: off == null
                ? 'not checked'
                : off == Duration.zero
                ? 'no cuts seen'
                : hoursOff(off),
            style: _faded(value, touch.value),
          ),
        ],
        middle(reading),
        top: floor + 6,
      );
    }
  }

  /// Words centred on [x] as far as the edges let them, from [top] down or with
  /// their foot on [bottom].
  void _text(
    Canvas canvas,
    Size size,
    List<TextSpan> spans,
    double x, {
    double? top,
    double? bottom,
  }) {
    final text = TextPainter(
      text: TextSpan(children: spans),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    text
      ..paint(
        canvas,
        Offset(
          (x - text.width / 2).clamp(0, math.max(0, size.width - text.width)),
          top ?? math.max(0, bottom! - text.height),
        ),
      )
      ..dispose();
  }

  static TextStyle _faded(TextStyle style, double strength) =>
      style.copyWith(color: style.color!.withValues(alpha: strength));

  @override
  bool shouldRepaint(_BarsPainter old) =>
      !listEquals(old.days, days) ||
      old.color != color ||
      old.label != label ||
      old.scaler != scaler;
}
