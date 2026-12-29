import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';
import 'package:lanka_radar/features/dates/view/month_page.dart';
import 'package:lanka_radar/features/dates/view/year_page.dart';
import 'package:lanka_radar/features/dates/widgets/month_look.dart';
import 'package:lanka_radar/features/dates/widgets/month_pager.dart';

/// Finds the places a month grows between.
final class GrowthPlaces {
  /// The year's page, and the days of each of its months.
  final year = GlobalKey();
  final months = [
    for (var month = 1; month <= DateTime.monthsPerYear; month++) GlobalKey(),
  ];

  /// The name and the days of a month on a page of its own.
  final name = GlobalKey();
  final days = GlobalKey();
}

/// A month growing out of its place in the year, or shrinking back into it. Its
/// name and days are drawn on their way from one to the other, and the rest of
/// the year moves with them as it fades, so the screen closes in on the month.
class Growth extends StatelessWidget {
  const Growth({
    required this.grown,
    required this.month,
    required this.places,
    required this.yearOffset,
    required this.year,
    super.key,
  });

  /// How far the month is when the year has gone, and when the rest of its own
  /// page begins to appear.
  static const yearGone = 0.5;
  static const pageComes = 0.75;

  /// From 0, in the year, to 1, on a page of its own.
  final Animation<double> grown;
  final MonthDates month;
  final GrowthPlaces places;

  /// How far the year's page was scrolled.
  final double yearOffset;
  final Widget year;

  @override
  Widget build(BuildContext context) {
    final way = _Way(this, context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          foregroundPainter: _MonthOnItsWay(way),
          child: Flow(delegate: _YearMovingOff(way), children: [year]),
        ),
      ),
    );
  }
}

/// Where the month is on its way. Asked while painting: only then are both of
/// its places laid out.
class _Way {
  _Way(this.growth, this._context)
    : colors = Theme.of(_context).colorScheme,
      text = MediaQuery.textScalerOf(_context),
      smallName = SmallMonth.nameStyle(_context, growth.month),
      largeName = monthNameStyle(_context);

  final Growth growth;
  final BuildContext _context;
  final ColorScheme colors;
  final TextScaler text;
  final TextStyle smallName;
  final TextStyle largeName;

  double get done => growth.grown.value;

  RenderBox get _small => _box(growth.places.months[_index]);
  RenderBox get _large => _box(growth.places.days);
  int get _index => growth.month.first.month - 1;

  MonthLook get _smallLook => MonthLook.small(colors, text, _small.size.width);

  /// How its days are drawn now.
  MonthLook get look => MonthLook.lerp(
    _smallLook,
    MonthLook.large(colors, text, _large.size.width - 2 * MonthPager.margin),
    done,
  );

  double get zoom => look.cell.width / _smallLook.cell.width;

  /// The corner of its days on the year's page.
  Offset get onYear =>
      _small.localToGlobal(Offset.zero, ancestor: _box(growth.places.year));

  /// The corner of its days now.
  Offset get days => Offset.lerp(
    _daysBefore,
    _large.localToGlobal(const Offset(MonthPager.margin, 0)) - _origin,
    done,
  )!;

  Offset get _daysBefore => onYear - Offset(0, growth.yearOffset);

  /// Where its name stands now, and how large it is beside its size on the
  /// month's page.
  (Offset, double) nameIn(double height) {
    final box = _box(growth.places.name);
    final corner = box.localToGlobal(box.size.bottomLeft(Offset.zero));
    final top = box.localToGlobal(Offset.zero);
    return (
      Offset.lerp(_daysBefore + SmallMonth.nameAbove, corner - _origin, done)!,
      lerpDouble(
        text.scale(smallName.fontSize!) / text.scale(largeName.fontSize!),
        (corner.dy - top.dy) / height,
        done,
      )!,
    );
  }

  Offset get _origin =>
      (_context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero);

  static RenderBox _box(GlobalKey key) =>
      key.currentContext!.findRenderObject()! as RenderBox;
}

class _YearMovingOff extends FlowDelegate {
  _YearMovingOff(this.way) : super(repaint: way.growth.grown);

  final _Way way;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: constraints.maxWidth);

  @override
  void paintChildren(FlowPaintingContext context) {
    final _Way(:days, :onYear, :zoom, :done) = way;
    context.paintChild(
      0,
      opacity: (1 - done / Growth.yearGone).clamp(0.0, 1.0),
      transform: Matrix4.identity()
        ..translateByDouble(days.dx, days.dy, 0, 1)
        ..scaleByDouble(zoom, zoom, 1, 1)
        ..translateByDouble(-onYear.dx, -onYear.dy, 0, 1),
    );
  }

  @override
  bool shouldRepaint(_YearMovingOff old) => old.way != way;
}

class _MonthOnItsWay extends CustomPainter {
  _MonthOnItsWay(this.way) : super(repaint: way.growth.grown);

  final _Way way;

  @override
  void paint(Canvas canvas, Size size) {
    final month = way.growth.month;
    final corner = way.days;
    canvas
      ..save()
      ..translate(corner.dx, corner.dy);
    way.look
      ..paint(canvas, month)
      ..dispose();
    canvas.restore();
    _paintName(canvas, month);
  }

  /// "Jan" with the rest of "January" appearing after it.
  void _paintName(Canvas canvas, MonthDates month) {
    final color = Color.lerp(
      way.smallName.color,
      way.largeName.color,
      way.done,
    )!;
    final short = shortMonth(month.first);
    final name = TextPainter(
      text: TextSpan(
        text: short,
        style: way.largeName.copyWith(color: color),
        children: [
          TextSpan(
            text: fullMonth(month.first).substring(short.length),
            style: TextStyle(color: color.withValues(alpha: way.done)),
          ),
        ],
      ),
      textScaler: way.text,
      textDirection: TextDirection.ltr,
    )..layout();
    final (corner, scale) = way.nameIn(name.height);
    canvas
      ..save()
      ..translate(corner.dx, corner.dy)
      ..scale(scale);
    name
      ..paint(canvas, Offset(0, -name.height))
      ..dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MonthOnItsWay old) => old.way != way;
}
