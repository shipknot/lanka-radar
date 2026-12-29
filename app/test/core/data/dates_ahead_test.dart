import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';

import '../../helpers/fake_branch.dart';
import '../../helpers/sample_dates.dart';

void main() {
  group('upcomingExams', () {
    final today = DateTime(2026, 10, 20);

    test('lists the exams ahead by their first day, with short names', () {
      final exams = upcomingExams([
        timetable(
          'exam-2479',
          'G.C.E. (Ordinary Level) Examination - 2026 Time Table',
          '2026-10-12',
          ['2026-12-09', '2026-12-08'],
        ),
        timetable(
          'exam-2465',
          'General Information Technology Examination - 2026',
          '2026-09-18',
          ['2026-10-24'],
        ),
      ], today);

      expect([for (final exam in exams) exam.name], ['GIT 2026', 'O/L 2026']);
      expect(exams.last.first, DateTime(2026, 12, 8));
      expect(exams.last.last, DateTime(2026, 12, 9));
    });

    test('an amended timetable takes the place of the one before', () {
      final exams = upcomingExams([
        timetable(
          'exam-2',
          'Advanced Level Examination - 2027 (Amended)',
          '2026-09-01',
          ['2027-08-11'],
        ),
        timetable('exam-1', 'Advanced Level Examination - 2027', '2026-06-01', [
          '2027-08-10',
        ]),
      ], today);

      expect(exams.single.item.id, 'exam-2');
    });

    test('leaves out exams that are over and items without days', () {
      final exams = upcomingExams([
        timetable(
          'exam-2421',
          'Advanced Level Examination - 2026',
          '2026-08-07',
          ['2026-08-10', '2026-09-05'],
        ),
        timetable(
          'exam-9',
          'Ordinary Level Examination - 2026 Notice',
          '2026-10-01',
          [],
        ),
      ], today);

      expect(exams, isEmpty);
    });

    test('an exam on now is still listed', () {
      final exams = upcomingExams([
        timetable('exam-1', 'Ordinary Level Examination - 2026', '2026-10-01', [
          '2026-10-19',
          '2026-10-21',
        ]),
      ], today);

      expect(exams, hasLength(1));
    });

    test('examDates has those that are over too', () {
      final exams = examDates([
        timetable('exam-2', 'Ordinary Level Examination - 2026', '2026-10-01', [
          '2026-12-08',
        ]),
        timetable('exam-1', 'Advanced Level Examination - 2025', '2025-08-07', [
          '2025-11-10',
        ]),
      ]);

      expect([for (final exam in exams) exam.name], ['A/L 2025', 'O/L 2026']);
    });
  });

  group('holidayBreaks', () {
    HolidayBreak breakOf(List<HolidayNow> holidays) =>
        holidayBreaks(holidays).single;

    test('each holiday is in one, long or not', () {
      final breaks = holidayBreaks([
        holiday('2027-04-14', "Sinhala and Tamil New Year's Day"),
        holiday('2027-04-13', "Sinhala and Tamil New Year's Eve"),
        holiday('2027-03-10', 'Eid al-Fitr'),
        holiday('2027-02-20', 'Navam Full Moon Poya Day'),
      ]);

      expect(
        [for (final off in breaks) (off.first, off.length, off.isLong)],
        [
          (DateTime(2027, 2, 20), 2, false),
          (DateTime(2027, 3, 10), 1, false),
          (DateTime(2027, 4, 13), 2, false),
        ],
      );
      expect(
        [for (final holiday in breaks.last.holidays) holiday.name],
        [
          "Sinhala and Tamil New Year's Eve",
          "Sinhala and Tamil New Year's Day",
        ],
      );
    });

    test('a working day between it and a weekend is worth taking off', () {
      final thursday = breakOf([holiday('2027-02-04', 'National Day')]);
      final tuesday = breakOf([
        holiday('2027-04-20', 'Bak Full Moon Poya Day'),
      ]);
      final wednesday = breakOf([holiday('2027-03-10', 'Eid al-Fitr')]);

      expect(thursday.leave, (day: DateTime(2027, 2, 5), makes: 4));
      expect(tuesday.leave, (day: DateTime(2027, 4, 19), makes: 4));
      expect(wednesday.leave, isNull);
    });

    test('of the days on its two sides, the one that makes more', () {
      final breaks = holidayBreaks([
        holiday('2027-05-17', 'Eid al-Adha'),
        holiday('2027-05-19', 'Vesak Full Moon Poya Day'),
        holiday('2027-05-20', 'Day after Vesak Full Moon Poya Day'),
      ]);

      // Tuesday joins Saturday to Thursday; Friday only Wednesday to Sunday.
      expect(breaks.last.leave, (day: DateTime(2027, 5, 18), makes: 6));
    });

    test('two holidays on a day are both in it', () {
      final may = breakOf([
        holiday('2026-05-01', 'Adhi Vesak Full Moon Poya Day'),
        holiday('2026-05-01', 'May Day'),
      ]);

      expect(may.length, 3);
      expect(may.holidays, hasLength(2));
    });
  });

  group('longWeekends', () {
    final today = DateTime(2026, 1, 1);

    test('a holiday on a Friday or Monday makes three days', () {
      final weekends = longWeekends([
        holiday('2026-04-03', 'Good Friday'),
        holiday('2026-06-29', 'Poson Full Moon Poya Day'),
      ], today);

      expect(
        [for (final weekend in weekends) (weekend.first, weekend.length)],
        [(DateTime(2026, 4, 3), 3), (DateTime(2026, 6, 27), 3)],
      );
    });

    test('holidays side by side run on into the weekend', () {
      final weekends = longWeekends([
        holiday('2026-04-13', 'Day prior to Sinhala and Tamil New Year Day'),
        holiday('2026-04-14', 'Sinhala and Tamil New Year Day'),
      ], today);

      expect(weekends.single.first, DateTime(2026, 4, 11));
      expect(weekends.single.last, DateTime(2026, 4, 14));
      expect(weekends.single.holidays, hasLength(2));
    });

    test('a holiday on a weekend day or midweek makes none', () {
      final weekends = longWeekends([
        holiday('2026-10-25', 'Vap Full Moon Poya Day'),
        holiday('2026-11-11', 'Midweek holiday'),
      ], today);

      expect(weekends, isEmpty);
    });

    test('those that are over go', () {
      final weekends = longWeekends([
        holiday('2026-04-03', 'Good Friday'),
        holiday('2026-11-09', 'Deepavali'),
      ], DateTime(2026, 10, 20));

      expect(weekends.single.first, DateTime(2026, 11, 7));
    });
  });

  test("the weekly gazette's applications still open, soonest to close "
      'first', () {
    final items = [
      for (final json in [
        notice('weekly-2510-a', '2026-10-09', closes: '2026-11-09'),
        notice('weekly-2510-b', '2026-10-09', closes: '2026-10-30'),
        notice('weekly-2509-a', '2026-10-02', closes: '2026-10-16'),
        notice('weekly-2510-c', '2026-10-09'),
        item('gazette-2510-20', '2026-10-12'),
      ])
        FeedItem.fromJson(json),
    ];

    expect(
      [
        for (final item in applicationsClosing(items, DateTime(2026, 10, 20)))
          item.id,
      ],
      ['weekly-2510-b', 'weekly-2510-a'],
    );
  });
}
