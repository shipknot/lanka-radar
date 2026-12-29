import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';

import '../../helpers/fake_sources.dart' show home;
import '../../helpers/sample_dates.dart';

/// The calendar on Monday 28 December 2026, when the year's holidays are over.
DatesBook bookOn({
  DateTime? today,
  List<HolidayNow>? holidays,
  List<FeedItem> items = const [],
  PowerNow? power,
}) => DatesBook(
  now: NowData(allHolidays: holidays ?? sampleHolidays, power: power),
  items: items,
  today: today ?? DateTime(2026, 12, 28),
);

void main() {
  group('a year', () {
    test('counts its holidays, those that are over too, and its long '
        'weekends', () {
      final book = bookOn();

      expect(book.year(2027).holidays, 25);
      expect(book.year(2027).longWeekends, 9);
      expect(book.year(2026).holidays, 4);
      expect(book.year(2026).longWeekends, 1);
    });

    test('counts a day with two holidays once', () {
      final book = bookOn(
        holidays: [
          holiday('2026-05-01', 'Adhi Vesak Full Moon Poya Day'),
          holiday('2026-05-01', 'May Day'),
        ],
      );

      expect(book.year(2026).holidays, 1);
      expect(book.month(DateTime(2026, 5)).entries, hasLength(2));
    });

    test('is the one of the next holiday, today included', () {
      DatesBook on(DateTime day) => bookOn(today: day);

      expect(on(DateTime(2026, 12, 25)).opensAt, 2026);
      expect(on(DateTime(2026, 12, 26)).opensAt, 2027);
      expect(
        on(DateTime(2027, 1, 15)).next!.holiday.name,
        'Tamil Thai Pongal Day',
      );
      expect(on(DateTime(2028, 1, 3)).next, isNull);
      expect(on(DateTime(2028, 1, 3)).opensAt, 2028);
    });

    test('is there when something is known about it', () {
      (int, int) years({
        List<HolidayNow> holidays = const [],
        List<FeedItem> items = const [],
      }) {
        final book = bookOn(holidays: holidays, items: items);
        return (book.firstYear, book.lastYear);
      }

      expect(years(), (2026, 2026));
      expect(years(holidays: sampleHolidays), (2026, 2027));
      expect(years(items: [vacancy('a', '2027-01-08')]), (2026, 2027));
      // Over since long, and a date read wrong off a gazette.
      expect(
        years(
          items: [
            timetable(
              'exam-1',
              'Ordinary Level Examination - 2024',
              '2025-01-02',
              ['2025-03-17'],
            ),
            vacancy('b', '2072-01-08'),
          ],
        ),
        (2026, 2026),
      );
    });
  });

  test('months run on from one year to the next, and end with them', () {
    final book = bookOn();

    expect(book.months, 24);
    expect(book.monthAt(book.indexOf(DateTime(2027, 5))), DateTime(2027, 5));
    expect(book.monthBeside(DateTime(2026, 12), 1), DateTime(2027));
    expect(book.monthBeside(DateTime(2026), -1), isNull);
    expect(book.monthBeside(DateTime(2027, 12), 1), isNull);
    expect(book.yearBeside(2027, -1), 2026);
    expect(book.yearBeside(2027, 1), isNull);
  });

  group('a month', () {
    final power = PowerNow(
      places: [
        PlaceCuts(place: home, ahead: [shedding(DateTime(2027, 1, 15, 19))]),
      ],
    );

    test('has what happens in it by day, holidays first on a day', () {
      final january = bookOn(
        items: [
          vacancy('late', '2027-01-15'),
          vacancy('soon', '2027-01-01'),
          timetable('exam-2', 'Scholarship Examination - 2027', '2026-12-01', [
            '2027-01-15',
            '2027-01-16',
          ]),
        ],
        power: power,
      ).month(DateTime(2027));

      expect(
        [for (final entry in january.entries) (entry.first.day, entry.mark)],
        [
          (1, DayMark.closing),
          (15, DayMark.holiday),
          (15, DayMark.exam),
          (15, DayMark.closing),
          (15, DayMark.cut),
          (22, DayMark.holiday),
        ],
      );
      expect(january.onDay.keys, [1, 15, 16, 22]);
      expect(january.onDay[15], hasLength(4));
      expect(january.holds(16, DayMark.exam), isTrue);
      expect(january.holds(16, DayMark.holiday), isFalse);
      expect(january.marks, DayMark.values.toSet());
    });

    test('keeps holidays and exams that are over, not closing dates', () {
      final december = bookOn(
        items: [sampleExam, vacancy('gone', '2026-12-18')],
      ).month(DateTime(2026, 12));

      expect(
        [for (final entry in december.entries) entry.first.day],
        [11, 23, 25],
      );
      // Not the days between two papers.
      expect(december.onDay.keys, [11, 12, 14, 15, 17, 19, 23, 25]);
    });

    test('has a row for each, or one for more than two applications that '
        'close on a day', () {
      final january = bookOn(
        items: [
          for (final (index, closes) in [
            '2027-01-08',
            '2027-01-15',
            '2027-01-15',
            '2027-01-29',
            '2027-01-29',
            '2027-01-29',
          ].indexed)
            vacancy('$index', closes),
        ],
      ).month(DateTime(2027));

      expect(
        [for (final row in january.rows) (row.first.first.day, row.length)],
        [(8, 1), (15, 1), (15, 1), (15, 1), (22, 1), (29, 3)],
      );
    });

    test('has as many weeks as its days touch', () {
      final year = bookOn().year(2027);

      expect(year.months[1].lead, 0);
      expect(year.months[1].weeks, 4);
      expect(year.months[4].lead, 5);
      expect(year.months[4].weeks, 6);
    });

    test('knows today and what is over', () {
      final book = bookOn();
      final december = book.month(DateTime(2026, 12));

      expect(december.isToday(28), isTrue);
      expect(december.isPast(27), isTrue);
      expect(december.isPast(28), isFalse);
      expect(book.month(DateTime(2026, 11)).isPast(30), isTrue);
      expect(book.month(DateTime(2027)).isPast(1), isFalse);
    });

    test('has the days of a long weekend that are in it', () {
      final book = bookOn(
        holidays: [holiday('2027-03-01', 'A Monday holiday')],
      );
      final february = book.month(DateTime(2027, 2));
      final march = book.month(DateTime(2027, 3));

      expect(february.longRuns, [(27, 28)]);
      expect(march.longRuns, [(1, 1)]);
      expect(february.isInLongWeekend(26), isFalse);
      expect(february.isInLongWeekend(28), isTrue);
      expect(book.year(2027).longWeekends, 1);
    });
  });

  group('the day to take off', () {
    List<(int, int?)> hints(DatesBook book, int month) => [
      for (final entry in book.month(DateTime(2027, month)).entries)
        if (entry is HolidayEntry) (entry.first.day, entry.leave?.day.day),
    ];

    test('is said with the first holiday of a run, unless it is long', () {
      final book = bookOn();

      expect(hints(book, 2), [(4, 5), (20, null)]);
      expect(hints(book, 4), [(13, 12), (14, null), (20, 19)]);
      // Monday the 17th has its three days already.
      expect(hints(book, 5), [(1, null), (17, null), (19, 18), (20, null)]);
    });

    test('is said once when it joins two holidays', () {
      final book = bookOn(
        holidays: [
          holiday('2027-07-18', 'A Sunday holiday'),
          holiday('2027-07-20', 'A Tuesday holiday'),
        ],
      );

      expect(hints(book, 7), [(18, 19), (20, null)]);
    });

    test('is not said once it is too late', () {
      expect(hints(bookOn(today: DateTime(2027, 2, 4)), 2).first, (4, 5));
      expect(hints(bookOn(today: DateTime(2027, 2, 5)), 2).first, (4, null));
    });
  });
}
