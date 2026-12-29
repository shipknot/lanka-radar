import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/holidays.dart';
import 'package:lanka_radar/core/format/outages.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';

/// "Thai Pongal", "O/L 2026", "Marine Engineer closes" or "Load shedding at
/// Home".
String dateTitle(DateEntry entry) => switch (entry) {
  HolidayEntry(:final holiday) => shortHoliday(holiday.name),
  ExamEntry(:final exam) => exam.name,
  ClosingEntry(:final item) => '${cardTitle(item)} closes',
  CutEntry(:final place, :final cut) => '${cut.name} at ${place.name}',
};

/// The title of a row, for one thing or for the applications that share it:
/// "6 applications close".
String rowTitle(List<DateEntry> row) => row.length == 1
    ? dateTitle(row.single)
    : '${row.length} applications close';

/// Its days, where the month is known: "Friday 15, 3 days off", "Thursday 4.
/// Take Friday off for 4 days", "Friday 11 to Saturday 19" or "Tuesday 20,
/// 19:30 to 20:30".
String dateDetail(DateEntry entry) => switch (entry) {
  HolidayEntry(:final leave) => [
    _holidayDay(entry, dayInMonth(entry.first)),
    if (leave != null) _leaveHint(leave),
  ].join('. '),
  ExamEntry(:final first, :final last) =>
    first == last
        ? dayInMonth(first)
        : first.month == last.month
        ? '${dayInMonth(first)} to ${dayInMonth(last)}'
        : '${fullDay(first)} to ${fullDay(last)}',
  ClosingEntry(:final first) => dayInMonth(first),
  CutEntry(:final first, :final cut) =>
    '${dayInMonth(first)}, ${cutHours(cut)}',
};

/// "Friday 15 January, 3 days off", for the next holiday.
String nextDetail(HolidayEntry entry) =>
    _holidayDay(entry, fullDay(entry.first));

String _holidayDay(HolidayEntry entry, String day) => [
  day,
  if (entry.off.isLong) '${entry.off.length} days off',
  if (entry.holiday.tentative) 'may change',
].join(', ');

String _leaveHint(({DateTime day, int makes}) leave) =>
    'Take ${fullWeekday(leave.day)} off for ${leave.makes} days';

/// Its name as the source has it: "Tamil Thai Pongal Day".
String officialName(DateEntry entry) => switch (entry) {
  HolidayEntry(:final holiday) => holiday.name,
  ClosingEntry(:final item) => cardTitle(item),
  ExamEntry() || CutEntry() => dateTitle(entry),
};

/// What goes under the name: a holiday's Tamil one, an exam's notice, or who
/// the applications go to.
String? nameBeside(DateEntry entry) => switch (entry) {
  HolidayEntry(:final holiday) => holiday.tamil,
  ExamEntry(:final exam) => exam.item.headlineEn,
  ClosingEntry(:final item) => item.issuer,
  CutEntry() => null,
};

/// "Friday 15 January 2027", or "Friday 11 to Saturday 19 December 2026".
String datesInFull(DateEntry entry) =>
    '${_span(entry.first, entry.last)} ${entry.last.year}';

/// What else there is to know: "3 days off, Friday 15 to Sunday 17 January",
/// "This date may still change", "Applications close, 4 days left".
List<String> dateFacts(
  DateEntry entry, {
  required DateTime today,
}) => switch (entry) {
  HolidayEntry(:final holiday, :final off, :final leave) => [
    if (off.isLong) '${off.length} days off, ${_span(off.first, off.last)}',
    if (leave != null) _leaveHint(leave),
    if (holiday.tentative) 'This date may still change',
  ],
  ExamEntry(:final days) => [if (days.length > 1) '${days.length} exam days'],
  ClosingEntry() => ['Applications close', ?dateCountdown(entry, today: today)],
  CutEntry(:final cut) => [
    cutHours(cut),
    if (cut.group case final group?) 'Group $group',
  ],
};

/// "Friday 15 January", "Friday 15 to Sunday 17 January", or with both months.
String _span(DateTime first, DateTime last) => first == last
    ? fullDay(first)
    : '${first.month == last.month ? dayInMonth(first) : fullDay(first)}'
          ' to ${fullDay(last)}';

/// How far off it is: "18 days", "Tomorrow", "On now" in the middle of an exam,
/// "4 days left" to apply; null once it is over.
String? dateCountdown(DateEntry entry, {required DateTime today}) {
  if (entry.last.isBefore(today)) {
    return null;
  }
  if (entry is ClosingEntry) {
    return daysLeft(entry.last, today: today);
  }
  return switch (daysBetween(today, entry.first)) {
    0 => 'Today',
    1 => 'Tomorrow',
    < 0 => 'On now',
    final days => '$days days',
  };
}

String holidayCount(int count) => count == 1 ? '1 holiday' : '$count holidays';

String longWeekendCount(int count) =>
    count == 1 ? '1 long weekend' : '$count long weekends';

/// "25 holidays, 9 long weekends", or that a year's aren't known.
String yearNote(YearDates year) => year.holidays == 0
    ? 'No holidays yet'
    : _counts(year.holidays, year.longWeekends).join(', ');

/// "January, 2 holidays, 1 long weekend", for a screen reader.
String monthLabel(MonthDates month) => [
  fullMonth(month.first),
  ..._counts(month.holidays, month.longWeekends.length),
].join(', ');

List<String> _counts(int holidays, int longWeekends) => [
  if (holidays > 0) holidayCount(holidays),
  if (longWeekends > 0) longWeekendCount(longWeekends),
];

/// "Friday 15 January, Thai Pongal, long weekend", for a screen reader.
String dayLabel(MonthDates month, int day) => [
  fullDay(month.dateOf(day)),
  if (month.isToday(day)) 'today',
  for (final row in inRows(month.onDay[day] ?? const [])) rowTitle(row),
  if (month.isInLongWeekend(day)) 'long weekend',
].join(', ');
