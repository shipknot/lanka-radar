import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/press.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/dates/date_words.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';
import 'package:lanka_radar/features/dates/widgets/date_row.dart';
import 'package:lanka_radar/features/dates/widgets/dates_legend.dart';
import 'package:lanka_radar/features/dates/widgets/month_look.dart';
import 'package:lanka_radar/features/dates/widgets/turn_in.dart';

/// The next holiday, and under it a whole year on one screen.
class YearPage extends StatelessWidget {
  const YearPage({
    required this.book,
    required this.year,
    required this.months,
    required this.away,
    required this.turn,
    required this.from,
    required this.onMonth,
    required this.onYear,
    super.key,
  });

  final DatesBook book;
  final int year;

  /// Find the days of each month.
  final List<GlobalKey> months;

  /// The month that has grown out of its place, which stays empty.
  final ValueListenable<DateTime?> away;

  /// The year arriving from one side; see [TurnIn].
  final Animation<double> turn;
  final double from;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<int> onYear;

  @override
  Widget build(BuildContext context) {
    final shown = book.year(year);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (book.next case final next?)
          _NextHoliday(
            next,
            today: book.today,
            onTap: () => onMonth(next.first),
          ),
        TurnIn(
          turn: turn,
          from: from,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _YearHeader(
                shown,
                before: book.yearBeside(year, -1),
                after: book.yearBeside(year, 1),
                onYear: onYear,
              ),
              _Months(shown, places: months, away: away, onMonth: onMonth),
            ],
          ),
        ),
        const DatesLegend(marks: {DayMark.holiday}, longWeekend: true),
      ],
    );
  }
}

/// Whether text is too large for three months across, or for a note beside the
/// year.
bool _isLarge(TextScaler text) => text.scale(10) > 12;

/// A phone on its side, where twice as many months go across.
bool _isWide(BoxConstraints page) => page.maxWidth > 600;

/// The next holiday and how far off it is; a tap opens its month.
class _NextHoliday extends StatelessWidget {
  const _NextHoliday(this.entry, {required this.today, required this.onTap});

  final HolidayEntry entry;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Panel(
      onTap: onTap,
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: LeadWords(
        mark: RoundIcon(dateIcon(entry)),
        title: dateTitle(entry),
        lines: [LeadLine(nextDetail(entry))],
        end: DaysTo(
          entry.first,
          today: today,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  );
}

/// The year, large, with what is in it, and arrows to the ones beside it that
/// something is known about.
class _YearHeader extends StatelessWidget {
  const _YearHeader(
    this.year, {
    required this.before,
    required this.after,
    required this.onYear,
  });

  final YearDates year;
  final int? before;
  final int? after;
  final ValueChanged<int> onYear;

  static const _size = 30.0;
  static const _noteSize = 13.8;

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context);
    final noteUnder = _isLarge(text);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        pageMargin,
        10,
        pageMargin,
        noteUnder ? 8 : 0,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  '${year.year}',
                  style: AppText.row(context).copyWith(
                    fontSize: _size,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.9,
                    fontFeatures: tabular,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (before case final before?)
                _arrow(context, AppIcons.previous, before),
              if (after case final after?)
                _arrow(context, AppIcons.next, after),
              // As tall without arrows.
              const SizedBox(height: kMinInteractiveDimension),
            ],
          ),
          Padding(
            // Down to the year's baseline.
            padding: EdgeInsets.only(
              top: noteUnder
                  ? 0
                  : 0.7 * (text.scale(_size) - text.scale(_noteSize)),
            ),
            child: Text(
              yearNote(year),
              style: AppText.detail(context).copyWith(fontSize: _noteSize),
            ),
          ),
        ],
      ),
    );
  }

  Widget _arrow(BuildContext context, IconData icon, int year) => IconButton(
    tooltip: '$year',
    iconSize: 18,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
    icon: Icon(icon),
    onPressed: () => onYear(year),
  );
}

/// The twelve months, three across, or two with large text; on a phone on its
/// side, twice as many.
class _Months extends StatefulWidget {
  const _Months(
    this.year, {
    required this.places,
    required this.away,
    required this.onMonth,
  });

  final YearDates year;
  final List<GlobalKey> places;
  final ValueListenable<DateTime?> away;
  final ValueChanged<DateTime> onMonth;

  @override
  State<_Months> createState() => _MonthsState();
}

class _MonthsState extends State<_Months> {
  static const _margin = 10.0;

  /// What the look was worked out from, and the look.
  Object? _source;
  MonthLook? _look;

  @override
  void dispose() {
    _look?.dispose();
    super.dispose();
  }

  MonthLook _lookFor(ColorScheme colors, TextScaler text, double width) {
    final source = (colors, text, width);
    if (source != _source) {
      _source = source;
      _look?.dispose();
      _look = MonthLook.small(colors, text, width);
    }
    return _look!;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = MediaQuery.textScalerOf(context);
    final months = widget.year.months;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _margin),
      child: LayoutBuilder(
        builder: (context, page) {
          final across = (_isLarge(text) ? 2 : 3) * (_isWide(page) ? 2 : 1);
          final width = page.maxWidth / across;
          final look = _lookFor(colors, text, width - 2 * SmallMonth.margin);
          return Column(
            children: [
              for (var first = 0; first < months.length; first += across)
                _row(months.sublist(first, first + across), look),
            ],
          );
        },
      ),
    );
  }

  Widget _row(List<MonthDates> months, MonthLook look) {
    final weeks = months.map((month) => month.weeks).reduce(math.max);
    return Row(
      children: [
        for (final month in months)
          Expanded(
            child: SmallMonth(
              month,
              look: look,
              weeks: weeks,
              place: widget.places[month.first.month - 1],
              away: widget.away,
              onTap: () => widget.onMonth(month.first),
            ),
          ),
      ],
    );
  }
}

/// A month of the year: a tap opens it.
class SmallMonth extends StatelessWidget {
  const SmallMonth(
    this.month, {
    required this.look,
    required this.weeks,
    required this.place,
    required this.away,
    required this.onTap,
    super.key,
  });

  /// Around it, inside what a finger can press.
  static const margin = 6.0;
  static const _between = 7.0;

  /// From the corner of its days to that of its name, which is over them.
  static const nameAbove = Offset(3, -2);

  static TextStyle nameStyle(BuildContext context, MonthDates month) {
    final colors = Theme.of(context).colorScheme;
    return AppText.row(context).copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: month.isPast(month.length)
          ? colors.onSurfaceVariant
          : colors.onSurface,
    );
  }

  final MonthDates month;
  final MonthLook look;

  /// How many weeks it leaves room for: as many as the months beside it.
  final int weeks;

  /// Finds its days.
  final Key place;

  /// The month that has grown out of its place, which stays empty.
  final ValueListenable<DateTime?> away;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: monthLabel(month),
    onTap: onTap,
    excludeSemantics: true,
    child: Press(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: margin,
            vertical: _between,
          ),
          child: ValueListenableBuilder(
            valueListenable: away,
            builder: (context, away, child) => Visibility.maintain(
              visible: away != month.first,
              child: child!,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    left: nameAbove.dx,
                    bottom: -nameAbove.dy,
                  ),
                  child: Text(
                    shortMonth(month.first),
                    style: nameStyle(context, month),
                  ),
                ),
                RepaintBoundary(
                  key: place,
                  child: CustomPaint(
                    size: Size.fromHeight(weeks * look.cell.height),
                    painter: MonthPainter(month, look),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
