import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/features/dates/date_words.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';
import 'package:lanka_radar/features/dates/widgets/month_look.dart';

/// The days of [month], large, and a swipe away the months beside it. It runs
/// from edge to edge and is as tall as the month's weeks, growing and shrinking
/// under the finger.
class MonthPager extends StatefulWidget {
  const MonthPager({
    required this.book,
    required this.month,
    required this.onTurned,
    required this.onDay,
    super.key,
  });

  /// On both sides of the days.
  static const margin = 12.0;

  final DatesBook book;

  /// The first day of the month shown.
  final DateTime month;

  /// Called with the month a swipe is bringing in.
  final ValueChanged<DateTime> onTurned;

  /// A day was tapped that holds these.
  final void Function(DateTime day, List<DateEntry> entries) onDay;

  @override
  State<MonthPager> createState() => _MonthPagerState();
}

class _MonthPagerState extends State<MonthPager> {
  late final _pages = PageController(initialPage: _index)
    ..addListener(_scrolled);

  /// The page an arrow is turning to, so those on the way aren't reported.
  int? _going;

  /// What the look was worked out from, and the look.
  Object? _source;
  MonthLook? _look;

  int get _index => widget.book.indexOf(widget.month);

  @override
  void didUpdateWidget(MonthPager old) {
    super.didUpdateWidget(old);
    final index = _index;
    if (index == (_going ?? _pages.page!.round())) {
      return;
    }
    // The same month elsewhere: the calendar begins at another year now.
    if (widget.month == old.month || MediaQuery.disableAnimationsOf(context)) {
      _going = index;
      _pages.jumpToPage(index);
      _going = null;
    } else {
      unawaited(_turnTo(index));
    }
  }

  Future<void> _turnTo(int index) async {
    _going = index;
    await _pages.animateToPage(
      index,
      duration: Motion.medium,
      curve: Motion.enter,
    );
    if (mounted && _going == index) {
      _going = null;
      // A finger may have caught it on the way.
      _scrolled();
    }
  }

  void _scrolled() {
    if (_going != null) {
      return;
    }
    final index = _pages.page!.round();
    if (index != _index) {
      widget.onTurned(widget.book.monthAt(index));
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _look?.dispose();
    super.dispose();
  }

  MonthLook _lookFor(double width) {
    final colors = Theme.of(context).colorScheme;
    final text = MediaQuery.textScalerOf(context);
    final source = (colors, text, width);
    if (source != _source) {
      _source = source;
      _look?.dispose();
      _look = MonthLook.large(colors, text, width);
    }
    return _look!;
  }

  /// How many weeks to leave room for: the month's, or, between two of them, on
  /// the way from the one's to the other's.
  double get _weeks {
    final book = widget.book;
    final page = _pages.hasClients && _pages.position.haveDimensions
        ? _pages.page!.clamp(0.0, book.months - 1.0)
        : _index.toDouble();
    int weeks(int index) => book.month(book.monthAt(index)).weeks;
    return lerpDouble(weeks(page.floor()), weeks(page.ceil()), page % 1)!;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final look = _lookFor(constraints.maxWidth - 2 * MonthPager.margin);
      return ListenableBuilder(
        listenable: _pages,
        builder: (context, pages) =>
            SizedBox(height: _weeks * look.cell.height, child: pages),
        child: PageView.builder(
          controller: _pages,
          itemCount: widget.book.months,
          itemBuilder: (context, index) {
            final month = widget.book.month(widget.book.monthAt(index));
            return Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: MonthPager.margin,
              ),
              child: _LargeMonth(
                month,
                look,
                onDay: (day) =>
                    widget.onDay(month.dateOf(day), month.onDay[day]!),
              ),
            );
          },
        ),
      );
    },
  );
}

class _LargeMonth extends StatelessWidget {
  const _LargeMonth(this.month, this.look, {required this.onDay});

  final MonthDates month;
  final MonthLook look;
  final ValueChanged<int> onDay;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // The days say it themselves.
    excludeFromSemantics: true,
    onTapUp: (tap) {
      final day = look.dayAt(month, tap.localPosition);
      if (month.onDay.containsKey(day)) {
        onDay(day!);
      }
    },
    child: CustomPaint(painter: _DaysPainter(month, look, onDay: onDay)),
  );
}

/// [MonthPainter] with every day there for a screen reader.
class _DaysPainter extends MonthPainter {
  const _DaysPainter(super.month, super.look, {required this.onDay});

  final ValueChanged<int> onDay;

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (var day = 1; day <= month.length; day++)
          CustomPainterSemantics(
            rect: look.cellOf(month, day),
            properties: SemanticsProperties(
              label: dayLabel(month, day),
              textDirection: TextDirection.ltr,
              button: month.onDay.containsKey(day),
              onTap: month.onDay.containsKey(day) ? () => onDay(day) : null,
            ),
          ),
      ];
}
