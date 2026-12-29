import 'dart:math' as math;

import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/dates.dart';

/// Something on the calendar.
sealed class DateEntry {
  const DateEntry();

  /// How its days are marked.
  DayMark get mark;

  /// Its days, oldest first.
  List<DateTime> get days;

  DateTime get first => days.first;
  DateTime get last => days.last;
}

final class HolidayEntry extends DateEntry {
  const HolidayEntry(this.holiday, {required this.off, this.leave});

  final HolidayNow holiday;

  /// The days off it is part of.
  final HolidayBreak off;

  /// A working day beside it worth taking off, and how many days in a row that
  /// makes.
  final ({DateTime day, int makes})? leave;

  @override
  DayMark get mark => DayMark.holiday;

  @override
  List<DateTime> get days => [holiday.day];
}

final class ExamEntry extends DateEntry {
  const ExamEntry(this.exam);

  final ExamDates exam;

  @override
  DayMark get mark => DayMark.exam;

  @override
  List<DateTime> get days => exam.days;
}

/// The last day to apply for a post or an exam.
final class ClosingEntry extends DateEntry {
  const ClosingEntry(this.item);

  final FeedItem item;

  @override
  DayMark get mark => DayMark.closing;

  @override
  List<DateTime> get days => [item.closes!];
}

/// Load shedding to come at a place watched.
final class CutEntry extends DateEntry {
  const CutEntry(this.place, this.cut);

  final Place place;
  final PlannedCut cut;

  @override
  DayMark get mark => DayMark.cut;

  @override
  List<DateTime> get days {
    final PlannedCut(:start) = cut;
    return [DateTime(start.year, start.month, start.day)];
  }
}

/// [entries], which are by day, as a list shows them: a row each, but one for
/// all the applications that close on a day when there are more than two. A
/// weekly gazette may have twenty.
List<List<DateEntry>> inRows(List<DateEntry> entries) {
  final days = <List<DateEntry>>[];
  for (final entry in entries) {
    if (entry is ClosingEntry &&
        days.lastOrNull?.last is ClosingEntry &&
        days.last.last.first == entry.first) {
      days.last.add(entry);
    } else {
      days.add([entry]);
    }
  }
  return [
    for (final day in days)
      if (day.length > 2)
        day
      else ...[
        for (final entry in day) [entry],
      ],
  ];
}

/// A month of the calendar, its days counted from 1.
final class MonthDates {
  MonthDates({
    required this.first,
    required this.today,
    required this.entries,
    required this.longWeekends,
  });

  /// Its first day.
  final DateTime first;
  final DateTime today;

  /// What happens in it, by day.
  final List<DateEntry> entries;
  late final List<List<DateEntry>> rows = inRows(entries);

  /// The long weekends that touch it.
  final List<HolidayBreak> longWeekends;

  late final int length = DateTime(first.year, first.month + 1, 0).day;

  /// How many days its first week, which starts on a Monday, has before it.
  int get lead => first.weekday - 1;

  int get weeks => (lead + length + 6) ~/ 7;

  /// What each day that has something holds.
  late final Map<int, List<DateEntry>> onDay = {
    for (var day = 1; day <= length; day++)
      if ([
            for (final entry in entries)
              if (entry.days.contains(dateOf(day))) entry,
          ]
          case final held when held.isNotEmpty)
        day: held,
  };

  /// Each long weekend as the days of it in this month, first to last.
  late final List<(int, int)> longRuns = [
    for (final run in longWeekends)
      (
        math.max(1, daysBetween(first, run.first) + 1),
        math.min(length, daysBetween(first, run.last) + 1),
      ),
  ];

  /// The kinds of marks its days carry.
  late final Set<DayMark> marks = {for (final entry in entries) entry.mark};

  late final int _over = daysBetween(first, today);

  /// How many of its days are holidays.
  int get holidays =>
      onDay.keys.where((day) => holds(day, DayMark.holiday)).length;

  DateTime dateOf(int day) => DateTime(first.year, first.month, day);

  bool holds(int day, DayMark mark) =>
      onDay[day]?.any((entry) => entry.mark == mark) ?? false;

  bool isInLongWeekend(int day) =>
      longRuns.any((run) => day >= run.$1 && day <= run.$2);

  bool isToday(int day) => day == _over + 1;

  bool isPast(int day) => day <= _over;
}

/// A year of the calendar.
final class YearDates {
  const YearDates({
    required this.year,
    required this.months,
    required this.longWeekends,
  });

  final int year;
  final List<MonthDates> months;

  /// How many it has.
  final int longWeekends;

  /// How many of its days are holidays.
  int get holidays => months.fold(0, (sum, month) => sum + month.holidays);
}

/// What Dates shows, worked out once from what the phone has: the holidays and
/// exams known, over or not, the applications still open and the load shedding
/// to come.
final class DatesBook {
  DatesBook({
    required NowData now,
    required List<FeedItem> items,
    required this.today,
  }) : _runs = holidayBreaks(now.allHolidays) {
    _entries = [
      ..._holidays(),
      for (final exam in examDates(items)) ExamEntry(exam),
      for (final item in applicationsClosing(items, today)) ClosingEntry(item),
      for (final (place, cut) in cutsAhead(now.power)) CutEntry(place, cut),
    ];
    final years = {
      today.year,
      for (final entry in _entries)
        if (entry is HolidayEntry || _isAhead(entry)) entry.last.year,
    };
    firstYear = years.reduce(math.min);
    lastYear = years.reduce(math.max);
  }

  final DateTime today;
  final List<HolidayBreak> _runs;
  late final List<DateEntry> _entries;

  /// The years there is something to show for.
  late final int firstYear;
  late final int lastYear;

  /// The next holiday, today's included.
  late final HolidayEntry? next = _entries
      .whereType<HolidayEntry>()
      .where((entry) => !entry.first.isBefore(today))
      .firstOrNull;

  /// The year to show first: the next one, once this one's holidays are over.
  int get opensAt => next?.first.year ?? today.year;

  final _years = <int, YearDates>{};

  YearDates year(int year) => _years[year] ??= YearDates(
    year: year,
    months: [
      for (var month = 1; month <= 12; month++) _month(DateTime(year, month)),
    ],
    longWeekends: _runs
        .where((run) => run.isLong && run.holidays.first.day.year == year)
        .length,
  );

  /// The month that starts on [first].
  MonthDates month(DateTime first) => year(first.year).months[first.month - 1];

  /// How many months the calendar has, and which one is where among them.
  int get months => (lastYear - firstYear + 1) * DateTime.monthsPerYear;
  int indexOf(DateTime month) =>
      (month.year - firstYear) * DateTime.monthsPerYear + month.month - 1;
  DateTime monthAt(int index) => DateTime(firstYear, index + 1);

  /// The month [step] months after [month], or before it; null past the ends of
  /// the calendar.
  DateTime? monthBeside(DateTime month, int step) {
    final index = indexOf(month) + step;
    return index < 0 || index >= months ? null : monthAt(index);
  }

  int? yearBeside(int year, int step) {
    final beside = year + step;
    return beside < firstYear || beside > lastYear ? null : beside;
  }

  /// Worth a year of its own: not an exam long over, nor a date read wrong.
  bool _isAhead(DateEntry entry) =>
      !entry.last.isBefore(today) && entry.last.year <= today.year + 1;

  Iterable<HolidayEntry> _holidays() sync* {
    final suggested = <DateTime>{};
    for (final run in _runs) {
      final leave = run.leave;
      // Said once, and only while there is time to ask for it.
      final worth =
          !run.isLong &&
          leave != null &&
          leave.day.isAfter(today) &&
          suggested.add(leave.day);
      for (final (index, holiday) in run.holidays.indexed) {
        yield HolidayEntry(
          holiday,
          off: run,
          leave: worth && index == 0 ? leave : null,
        );
      }
    }
  }

  MonthDates _month(DateTime first) {
    final last = DateTime(first.year, first.month + 1, 0);
    bool touches(DateTime from, DateTime to) =>
        !from.isAfter(last) && !to.isBefore(first);
    return MonthDates(
      first: first,
      today: today,
      entries: [
        for (final entry in _entries)
          if (touches(entry.first, entry.last)) entry,
      ]..sort(_byDay),
      longWeekends: [
        for (final run in _runs)
          if (run.isLong && touches(run.first, run.last)) run,
      ],
    );
  }

  static int _byDay(DateEntry a, DateEntry b) =>
      switch (a.first.compareTo(b.first)) {
        0 => a.mark.index.compareTo(b.mark.index),
        final order => order,
      };
}
