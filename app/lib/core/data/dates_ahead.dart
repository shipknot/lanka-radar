import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/core/format/dates.dart';

/// An exam with the days its timetable sets, read from the timetable's PDF by
/// the workflow (`data.days` on the item).
final class ExamDates extends Equatable {
  const ExamDates({required this.item, required this.name, required this.days});

  final FeedItem item;

  /// "O/L 2026".
  final String name;

  /// Oldest first.
  final List<DateTime> days;

  DateTime get first => days.first;
  DateTime get last => days.last;

  @override
  List<Object?> get props => [item, name, days];
}

/// The exams whose last day is [today] or later, soonest first.
List<ExamDates> upcomingExams(List<FeedItem> items, DateTime today) => [
  for (final exam in examDates(items))
    if (!exam.last.isBefore(today)) exam,
];

/// Every exam with a timetable, over or not, oldest first. When a timetable is
/// amended, only the latest one for that exam is kept.
List<ExamDates> examDates(List<FeedItem> items) {
  final byName = <String, ExamDates>{};
  for (final item in items.where((item) => item.topic == 'exams')) {
    final days = _days(item.data['days']);
    final name = shortExam(item.headlineEn);
    if (days.isEmpty || name == null) {
      continue;
    }
    final held = byName[name];
    if (held == null || item.published.isAfter(held.item.published)) {
      byName[name] = ExamDates(item: item, name: name, days: days);
    }
  }
  return byName.values.toList()..sort((a, b) => a.first.compareTo(b.first));
}

List<DateTime> _days(Object? value) => [
  if (value is List)
    for (final day in value)
      if (day is String) DateTime.parse(day),
]..sort();

/// The vacancies and examinations still open on [today], the soonest to close
/// first; of two on a day, the newer.
List<FeedItem> applicationsClosing(List<FeedItem> items, DateTime today) =>
    [
      for (final item in items)
        if (!(item.closes?.isBefore(today) ?? true)) item,
    ]..sort((a, b) {
      final closes = a.closes!.compareTo(b.closes!);
      return closes == 0 ? b.published.compareTo(a.published) : closes;
    });

/// Days off in a row that public holidays make, with each other and with the
/// weekend beside them.
final class HolidayBreak extends Equatable {
  const HolidayBreak({
    required this.first,
    required this.last,
    required this.holidays,
    this.leave,
  });

  final DateTime first;
  final DateTime last;

  /// The holidays in them, in order.
  final List<HolidayNow> holidays;

  /// The one working day between these and more days off, and how many days in a
  /// row taking it off would make.
  final ({DateTime day, int makes})? leave;

  int get length => daysBetween(first, last) + 1;

  /// A long weekend.
  bool get isLong => length >= 3;

  @override
  List<Object?> get props => [first, last, holidays, leave];
}

/// The runs of days off that [holidays] make, oldest first: each holiday is in
/// one.
List<HolidayBreak> holidayBreaks(List<HolidayNow> holidays) {
  final byDay = <DateTime, List<HolidayNow>>{};
  for (final holiday in holidays) {
    byDay.putIfAbsent(dayOf(holiday.day), () => []).add(holiday);
  }
  bool off(DateTime day) =>
      day.weekday >= DateTime.saturday || byDay.containsKey(day);

  /// The last of the days off that follow [day], looking ahead (a [step] of 1)
  /// or back (-1).
  DateTime endOf(DateTime day, int step) {
    var end = day;
    while (off(_shift(end, step))) {
      end = _shift(end, step);
    }
    return end;
  }

  final runs = <HolidayBreak>[];
  for (final holiday in byDay.keys.toList()..sort()) {
    if (runs.isNotEmpty && !holiday.isAfter(runs.last.last)) {
      continue;
    }
    final first = endOf(holiday, -1);
    final last = endOf(holiday, 1);
    final before = _shift(first, -1);
    final after = _shift(last, 1);
    final from = endOf(before, -1);
    final to = endOf(after, 1);
    final leave = [
      if (from != before) (day: before, makes: daysBetween(from, last) + 1),
      if (to != after) (day: after, makes: daysBetween(first, to) + 1),
    ]..sort((a, b) => b.makes.compareTo(a.makes));
    runs.add(
      HolidayBreak(
        first: first,
        last: last,
        holidays: [
          for (var day = first; !day.isAfter(last); day = _shift(day, 1))
            ...?byDay[day],
        ],
        leave: leave.firstOrNull,
      ),
    );
  }
  return runs;
}

/// The long weekends that [holidays] make, from [today] on: runs of days off
/// three days long or more.
List<HolidayBreak> longWeekends(List<HolidayNow> holidays, DateTime today) => [
  for (final run in holidayBreaks(holidays))
    if (run.isLong && !run.last.isBefore(today)) run,
];

/// What a day of the calendar holds.
enum DayMark { holiday, exam, closing, cut }

/// [day] moved by whole days, safe across daylight saving.
DateTime _shift(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);
