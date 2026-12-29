import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';

/// How a month's days are drawn: small in the year, large on a page of their
/// own, or on the way between the two. Its numbers are laid out once and shared
/// by the months drawn with it.
final class MonthLook {
  MonthLook._({
    required this.colors,
    required this.cell,
    required this.number,
    required this.circle,
    required this.day,
    required this.weekend,
    required this.past,
    required this.detail,
  });

  /// In the year: [width] across, the holidays standing out of quiet days.
  factory MonthLook.small(ColorScheme colors, TextScaler text, double width) {
    final cell = width / DateTime.daysPerWeek;
    return MonthLook._(
      colors: colors,
      cell: Size(cell, cell * 1.07),
      number: math.min(text.scale(10.4), cell * 0.63),
      circle: cell * 0.92,
      day: colors.onSurfaceVariant,
      weekend: colors.outline,
      past: Color.lerp(colors.outline, colors.surface, 0.25)!,
      detail: 0,
    );
  }

  /// On a page of its own: every day easy to read and to tap.
  factory MonthLook.large(ColorScheme colors, TextScaler text, double width) {
    final cell = width / DateTime.daysPerWeek;
    final number = math.min(text.scale(16.5), cell * 0.48);
    final circle = math.min(math.max(37.0, number * 2), cell - 4);
    return MonthLook._(
      colors: colors,
      cell: Size(cell, math.max(48.0, circle + 9)),
      number: number,
      circle: circle,
      day: colors.onSurface,
      weekend: colors.onSurfaceVariant,
      past: Color.lerp(colors.onSurfaceVariant, colors.surface, 0.3)!,
      detail: 1,
    );
  }

  factory MonthLook.lerp(MonthLook small, MonthLook large, double t) =>
      MonthLook._(
        colors: large.colors,
        cell: Size.lerp(small.cell, large.cell, t)!,
        number: lerpDouble(small.number, large.number, t)!,
        circle: lerpDouble(small.circle, large.circle, t)!,
        day: Color.lerp(small.day, large.day, t)!,
        weekend: Color.lerp(small.weekend, large.weekend, t)!,
        past: Color.lerp(small.past, large.past, t)!,
        detail: lerpDouble(small.detail, large.detail, t)!,
      );

  final ColorScheme colors;

  /// The room a day has.
  final Size cell;

  /// How large its number is.
  final double number;

  /// Across the circle of a holiday, and the band of a long weekend.
  final double circle;
  final Color day;
  final Color weekend;
  final Color past;

  /// How far the marks for exams, closing dates and load shedding show, from 0
  /// to 1: the year leaves them out.
  final double detail;

  static const _ring = 2.0;

  final _numbers = <(int, Color, FontWeight), TextPainter>{};

  void dispose() {
    for (final number in _numbers.values) {
      number.dispose();
    }
    _numbers.clear();
  }

  Rect cellOf(MonthDates month, int day) {
    final place = month.lead + day - 1;
    return Offset(
          place % DateTime.daysPerWeek * cell.width,
          place ~/ DateTime.daysPerWeek * cell.height,
        ) &
        cell;
  }

  /// The day under [point], if one is.
  int? dayAt(MonthDates month, Offset point) {
    final column = point.dx ~/ cell.width;
    final row = point.dy ~/ cell.height;
    final day = row * DateTime.daysPerWeek + column - month.lead + 1;
    return column < DateTime.daysPerWeek && day >= 1 && day <= month.length
        ? day
        : null;
  }

  void paint(Canvas canvas, MonthDates month) {
    for (final (first, last) in month.longRuns) {
      final band = Paint()
        ..color = colors.primary.withValues(
          alpha: month.isPast(last) ? 0.12 : 0.24,
        );
      // A line of it for each week it is in.
      for (var from = first; from <= last;) {
        final sunday = from + 7 - month.dateOf(from).weekday;
        final to = math.min(last, sunday);
        final ends = Rect.fromPoints(
          cellOf(month, from).center,
          cellOf(month, to).center,
        ).inflate(circle / 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(ends, Radius.circular(circle / 2)),
          band,
        );
        from = to + 1;
      }
    }
    for (var day = 1; day <= month.length; day++) {
      _paintDay(canvas, month, day);
    }
  }

  void _paintDay(Canvas canvas, MonthDates month, int day) {
    final centre = cellOf(month, day).center;
    final holiday = month.holds(day, DayMark.holiday);
    final past = month.isPast(day);
    final today = month.isToday(day);
    if (holiday || today) {
      canvas.drawCircle(
        centre,
        circle / 2,
        Paint()
          ..color = !holiday
              ? colors.onSurface
              : past
              ? Color.lerp(colors.surface, colors.primary, 0.36)!
              : colors.primary,
      );
    }
    if (holiday && today) {
      _paintRing(canvas, centre, circle / 2 + _ring, colors.onSurface);
    }
    final number = _numberOf(
      day,
      _colorOf(month, day),
      holiday || today ? FontWeight.w600 : FontWeight.w400,
    );
    number.paint(canvas, centre - number.size.center(Offset.zero));
    if (detail > 0) {
      _paintMarks(canvas, month, day, centre);
    }
  }

  Color _colorOf(MonthDates month, int day) {
    final past = month.isPast(day);
    if (month.holds(day, DayMark.holiday)) {
      return past ? colors.onSurface.withValues(alpha: 0.75) : colors.onPrimary;
    }
    if (month.isToday(day)) {
      return colors.surface;
    }
    if (past) {
      return this.past;
    }
    if (month.isInLongWeekend(day)) {
      return colors.onSurface;
    }
    return month.dateOf(day).weekday > DateTime.friday ? weekend : this.day;
  }

  void _paintMarks(Canvas canvas, MonthDates month, int day, Offset centre) {
    final strength = month.isPast(day) ? detail * 0.5 : detail;
    var radius = (circle - _ring) / 2;
    for (final (mark, color) in [
      (DayMark.closing, colors.tertiary),
      (DayMark.exam, colors.primary),
    ]) {
      if (month.holds(day, mark)) {
        _paintRing(canvas, centre, radius, color.withValues(alpha: strength));
        radius -= _ring * 2;
      }
    }
    if (month.holds(day, DayMark.cut)) {
      final corner = centre + Offset(circle, -circle) * 0.38;
      canvas.drawCircle(
        corner,
        circle * 0.21,
        Paint()..color = colors.surface.withValues(alpha: detail),
      );
      _paintBolt(canvas, corner, colors.tertiary.withValues(alpha: detail));
    }
  }

  void _paintBolt(Canvas canvas, Offset centre, Color color) {
    const icon = AppIcons.lightningFilled;
    final bolt = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          fontSize: circle * 0.38,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    bolt
      ..paint(canvas, centre - bolt.size.center(Offset.zero))
      ..dispose();
  }

  void _paintRing(Canvas canvas, Offset centre, double radius, Color color) =>
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _ring
          ..color = color,
      );

  TextPainter _numberOf(int day, Color color, FontWeight weight) =>
      _numbers[(day, color, weight)] ??= TextPainter(
        text: TextSpan(
          text: '$day',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: number,
            fontWeight: weight,
            fontFeatures: tabular,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
}

/// A month's days, in a box as wide as its [look].
class MonthPainter extends CustomPainter {
  const MonthPainter(this.month, this.look);

  final MonthDates month;
  final MonthLook look;

  @override
  void paint(Canvas canvas, Size size) => look.paint(canvas, month);

  @override
  bool shouldRepaint(MonthPainter old) =>
      old.month != month || old.look != look;
}
