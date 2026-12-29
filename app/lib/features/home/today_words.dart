import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/holidays.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/format/outages.dart';
import 'package:lanka_radar/features/home/today_plan.dart';

// What Today says, a whole phrase at a time.

/// "11 more applications close this week".
String moreClosing(int count) => count == 1
    ? '1 more application closes this week'
    : '$count more applications close this week';

/// "Petrol 92 is down Rs 30".
String priceTitle(PriceChange price) {
  final by = amount(price.change.abs());
  final up = price.change > 0;
  if (!price.line.steps) {
    // The dollar moves every day: how far it went in a week is the news.
    return up
        ? 'The dollar is up Rs $by in a week'
        : 'The dollar is down Rs $by in a week';
  }
  final name = price.line.name;
  return up ? '$name is up Rs $by' : '$name is down Rs $by';
}

/// Since when a new price holds: "Since today", "From Friday 1 January".
String priceSince(PriceChange price, {required DateTime today}) {
  final day = price.line.since;
  return switch (daysBetween(day, today)) {
    -1 => 'From tomorrow',
    < 0 => 'From ${fullDay(day)}',
    0 => 'Since today',
    1 => 'Since yesterday',
    _ => 'Since ${fullDay(day)}',
  };
}

/// "Also changed: Diesel and Kerosene".
String alsoChanged(PriceChange price) =>
    'Also changed: ${listAnd(price.others)}';

/// "Thai Pongal", or "Vesak Poya and Day after Vesak".
String daysOffName(DaysOff off) =>
    listAnd([for (final holiday in off.holidays) shortHoliday(holiday.name)]);

/// "Friday 15 January, 3 days off".
String daysOffWhen(DaysOff off) => off.length == 1
    ? fullDay(off.day)
    : '${fullDay(off.day)}, ${off.length} days off';

/// "Starts Monday 4 January", or once it is on "Until Friday 18 December".
String examWhen(ExamDates exam, {required DateTime today}) =>
    switch (daysBetween(today, exam.first)) {
      < 0 => exam.last == today ? 'Ends today' : 'Until ${fullDay(exam.last)}',
      0 => 'Starts today',
      1 => 'Starts tomorrow',
      _ => 'Starts ${fullDay(exam.first)}',
    };

/// "6 new jobs", "2 new exams" or "6 new jobs, 2 exams".
String newInGazette(NewInGazette gazette) {
  final NewInGazette(:jobs, :exams) = gazette;
  final newJobs = jobs == 1 ? '1 new job' : '$jobs new jobs';
  return switch ((jobs, exams)) {
    (_, 0) => newJobs,
    (0, 1) => '1 new exam',
    (0, _) => '$exams new exams',
    (_, 1) => '$newJobs, 1 exam',
    _ => '$newJobs, $exams exams',
  };
}

/// "Gazette of 4 December".
String gazetteOf(DateTime week, {required DateTime today}) =>
    'Gazette of ${longDate(week, today: today)}';

/// "Load shedding at Home and Work".
String cutAheadTitle(CutAhead ahead) =>
    '${ahead.cut.name} at ${listAnd(ahead.places)}';

/// "Tomorrow 18:30 to 19:30, and 2 more this week".
String cutAheadWhen(CutAhead ahead, {required DateTime now}) {
  final times = cutTimes(ahead.cut, now: now);
  return ahead.more == 0 ? times : '$times, and ${ahead.more} more this week';
}

/// "In 3 h 58 m", up to a cut later today.
String startsIn(PlannedCut cut, {required DateTime now}) =>
    'In ${span(cut.start.difference(now))}';

/// "Off since 09:05, back by 17:00", as far as EDLCare says.
String? offLine(PlaceCuts cuts, {required DateTime now}) =>
    switch ((offSince(cuts, now: now), backBy(cuts, now: now))) {
      (final since?, final back?) =>
        '$since, ${back[0].toLowerCase()}${back.substring(1)}',
      (final since, final back) => since ?? back,
    };

/// "3 h 58 m", "1 h" or "45 m"; at least a minute.
String span(Duration duration) {
  final minutes = duration.inMinutes < 1 ? 1 : duration.inMinutes;
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return switch ((hours, rest)) {
    (0, _) => '$rest m',
    (_, 0) => '$hours h',
    _ => '$hours h $rest m',
  };
}
