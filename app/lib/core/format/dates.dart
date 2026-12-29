const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// The day [time] is on, as its midnight.
DateTime dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

/// 2026-10-12, as the data branch writes days.
String isoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Sat 8 Nov, for lists of days.
String weekdayDate(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';

/// Thursday 24 Dec, for a list of the last few days.
String dayName(DateTime day) => '${dayInMonth(day)} ${shortMonth(day)}';

/// 24 December in the current year, 24 December 2025 in any other.
String longDate(DateTime day, {required DateTime today}) =>
    '${day.day} ${_monthNames[day.month - 1]}'
    '${day.year == today.year ? '' : ' ${day.year}'}';

/// October, or October 2025 when it isn't in the current year.
String monthName(DateTime day, {required DateTime today}) =>
    day.year == today.year ? _monthNames[day.month - 1] : monthHeading(day);

/// 12 Oct 2026, the same on every phone whatever its language.
String shortDate(DateTime day) =>
    '${day.day} ${_months[day.month - 1]} ${day.year}';

/// 12 Oct in the current year, 12 Oct 2025 in any other.
String cardDate(DateTime day, {required DateTime today}) =>
    day.year == today.year
    ? '${day.day} ${_months[day.month - 1]}'
    : shortDate(day);

/// 16 Oct, 09:30 in local time (with the year when it isn't this one).
String dayTime(DateTime time, {required DateTime today}) {
  final local = time.toLocal();
  return '${cardDate(local, today: today)}, '
      '${clock(local.hour * 60 + local.minute)}';
}

/// 06:30 for [minutes] after midnight: the app's clock is always 24-hour.
String clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// October 2026, for the feed's month headings.
String monthHeading(DateTime day) => '${fullMonth(day)} ${day.year}';

/// October.
String fullMonth(DateTime day) => _monthNames[day.month - 1];

/// Oct.
String shortMonth(DateTime day) => _months[day.month - 1];

/// Friday.
String fullWeekday(DateTime day) => _weekdayNames[day.weekday - 1];

/// Friday 15, where the month is known.
String dayInMonth(DateTime day) => '${fullWeekday(day)} ${day.day}';

/// Friday 15 January, for a day not far off.
String fullDay(DateTime day) => '${dayInMonth(day)} ${fullMonth(day)}';

/// "Apply by Friday 1 January", "Apply by tomorrow", or "Apply today" on the
/// last day.
String applyBy(DateTime closes, {required DateTime today}) =>
    switch (daysBetween(today, closes)) {
      0 => 'Apply today',
      1 => 'Apply by tomorrow',
      _ => 'Apply by ${fullDay(closes)}',
    };

/// "Last day", "1 day left" or "4 days left" to do what ends on [day], and
/// "Closed" after it.
String daysLeft(DateTime day, {required DateTime today}) =>
    switch (daysBetween(today, day)) {
      < 0 => 'Closed',
      0 => 'Last day',
      1 => '1 day left',
      final days => '$days days left',
    };

/// How many days [to] is after [from], whatever a clock change between them did.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// "today", "tomorrow" or "in 6 days", from [today] (a day) to [day].
String inDays(DateTime day, {required DateTime today}) {
  final days = daysBetween(today, day);
  return switch (days) {
    0 => 'today',
    1 => 'tomorrow',
    _ => 'in $days days',
  };
}
