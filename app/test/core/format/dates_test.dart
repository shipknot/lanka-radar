import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/dates.dart';

void main() {
  test('short dates have no padding and an English month', () {
    expect(shortDate(DateTime(2026, 10, 2)), '2 Oct 2026');
    expect(shortDate(DateTime(2027, 1, 31)), '31 Jan 2027');
  });

  test('a day in full, and what is left of it where its month is known', () {
    final day = DateTime(2027, 1, 15);
    expect(fullDay(day), 'Friday 15 January');
    expect(dayInMonth(day), 'Friday 15');
    expect(fullWeekday(day), 'Friday');
    expect(fullMonth(day), 'January');
    expect(shortMonth(day), 'Jan');
    expect(monthHeading(day), 'January 2027');
  });

  test('days left count down to the last day', () {
    final today = DateTime(2026, 12, 28, 15);
    expect(daysLeft(DateTime(2027, 1, 1), today: today), '4 days left');
    expect(daysLeft(DateTime(2026, 12, 29), today: today), '1 day left');
    expect(daysLeft(DateTime(2026, 12, 28), today: today), 'Last day');
    expect(daysLeft(DateTime(2026, 12, 27), today: today), 'Closed');
  });

  test('a day to apply by goes by its weekday, and the last one is today', () {
    final closes = DateTime(2027, 1, 1);

    expect(
      applyBy(closes, today: DateTime(2026, 12, 28)),
      'Apply by Friday 1 January',
    );
    expect(applyBy(closes, today: DateTime(2026, 12, 31)), 'Apply by tomorrow');
    expect(applyBy(closes, today: closes), 'Apply today');
  });

  test('times are on a 24-hour clock', () {
    expect(clock(6 * 60), '06:00');
    expect(clock(23 * 60 + 5), '23:05');
    expect(
      dayTime(DateTime(2026, 10, 16, 9, 30), today: DateTime(2026, 10, 16)),
      '16 Oct, 09:30',
    );
  });
}
