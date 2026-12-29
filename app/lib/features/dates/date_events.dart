import 'package:lanka_radar/core/calendar.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/features/dates/date_words.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';

/// What of [entry] can go into the phone's calendar, each with the words that
/// offer it. For a holiday in a long weekend that is the weekend too.
List<(String, CalendarEvent)> calendarEvents(DateEntry entry) => [
  ('Add to calendar', _event(entry)),
  if (entry case HolidayEntry(:final off) when off.isLong)
    ('Add all ${off.length} days off', _longWeekend(off)),
];

CalendarEvent _event(DateEntry entry) => switch (entry) {
  HolidayEntry(:final holiday) => CalendarEvent(
    title: holiday.name,
    first: holiday.day,
    last: holiday.day,
    description: holiday.tamil,
  ),
  ExamEntry(:final exam) => CalendarEvent(
    title: exam.name,
    first: exam.first,
    last: exam.last,
    description: exam.item.headlineEn,
  ),
  ClosingEntry(:final item) => CalendarEvent(
    title: 'Applications close: ${cardTitle(item)}',
    first: item.closes!,
    last: item.closes!,
    description: item.issuer,
  ),
  CutEntry(:final cut) => CalendarEvent(
    title: dateTitle(entry),
    first: cut.start,
    last: cut.end,
    description: cut.group == null ? null : 'Group ${cut.group}',
    allDay: false,
  ),
};

CalendarEvent _longWeekend(HolidayBreak off) => CalendarEvent(
  title: 'Long weekend',
  first: off.first,
  last: off.last,
  description: [for (final holiday in off.holidays) holiday.name].join(', '),
);
