import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';

/// What the marks on the days above it mean.
class DatesLegend extends StatelessWidget {
  const DatesLegend({
    required this.marks,
    required this.longWeekend,
    super.key,
  });

  /// The marks there are to name.
  final Set<DayMark> marks;
  final bool longWeekend;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(pageMargin, 10, pageMargin, 4),
      child: Wrap(
        spacing: 18,
        runSpacing: 4,
        children: [
          if (marks.contains(DayMark.holiday))
            _Name('Holiday', _dot(colors.primary)),
          if (longWeekend)
            _Name(
              'Long weekend',
              _dot(colors.primary.withValues(alpha: 0.3), width: 22),
            ),
          if (marks.contains(DayMark.exam))
            _Name('Exam', _ring(colors.primary)),
          if (marks.contains(DayMark.closing))
            _Name('Closing date', _ring(colors.tertiary)),
          if (marks.contains(DayMark.cut))
            _Name(
              'Load shedding',
              Icon(AppIcons.lightningFilled, size: 14, color: colors.tertiary),
            ),
        ],
      ),
    );
  }

  static Widget _dot(Color color, {double width = 11}) => Container(
    width: width,
    height: 11,
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
  );

  static Widget _ring(Color color) => Container(
    width: 12,
    height: 12,
    decoration: ShapeDecoration(
      shape: CircleBorder(side: BorderSide(color: color, width: 2)),
    ),
  );
}

class _Name extends StatelessWidget {
  const _Name(this.name, this.mark);

  final String name;
  final Widget mark;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 7,
    children: [
      mark,
      Flexible(
        child: Text(
          name,
          style: AppText.detail(context).copyWith(fontSize: 13.3),
        ),
      ),
    ],
  );
}
