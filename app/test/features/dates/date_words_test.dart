import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/dates/date_words.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';

import '../../helpers/fake_sources.dart' show home;
import '../../helpers/sample_dates.dart';
import 'dates_book_test.dart' show bookOn;

void main() {
  final today = DateTime(2026, 12, 28);

  /// The first thing in the month [day] is in, from that day on.
  DateEntry entryOn(
    DateTime day, {
    List<HolidayNow>? holidays,
    List<FeedItem> items = const [],
    PowerNow? power,
  }) => bookOn(
    holidays: holidays,
    items: items,
    power: power,
  ).month(DateTime(day.year, day.month)).onDay[day.day]!.first;

  final pongal = entryOn(DateTime(2027, 1, 15));
  final national = entryOn(DateTime(2027, 2, 4));
  final ramazan = entryOn(DateTime(2027, 3, 10));
  final exam = entryOn(DateTime(2026, 12, 11), items: [sampleExam]);
  final closing = entryOn(
    DateTime(2027),
    items: [vacancy('a', '2027-01-01', headline: 'Marine Engineer')],
  );
  final cut = entryOn(
    DateTime(2027, 1, 2),
    power: PowerNow(
      places: [
        PlaceCuts(place: home, ahead: [shedding(DateTime(2027, 1, 2, 19))]),
      ],
    ),
  );

  test('a row says what it is and when, the month being known', () {
    expect(
      [
        for (final entry in [pongal, national, ramazan, exam, closing, cut])
          (dateTitle(entry), dateDetail(entry)),
      ],
      [
        ('Thai Pongal', 'Friday 15, 3 days off'),
        ('National Day', 'Thursday 4. Take Friday off for 4 days'),
        ('Ramazan Festival', 'Wednesday 10, may change'),
        ('O/L 2026', 'Friday 11 to Saturday 19'),
        ('Marine Engineer closes', 'Friday 1'),
        ('Load shedding at Home', 'Saturday 2, 19:00 to 20:00'),
      ],
    );
  });

  test('an exam of one day, or over the end of a month', () {
    String detail(List<String> days) => dateDetail(
      entryOn(
        DateTime.parse(days.first),
        holidays: const [],
        items: [
          timetable(
            'exam-1',
            'Advanced Level Examination - 2027',
            '2026-12-01',
            days,
          ),
        ],
      ),
    );

    expect(detail(['2027-02-01']), 'Monday 1');
    expect(
      detail(['2027-02-26', '2027-03-01']),
      'Friday 26 February to Monday 1 March',
    );
  });

  test('the next holiday comes with its month', () {
    expect(nextDetail(pongal as HolidayEntry), 'Friday 15 January, 3 days off');
  });

  test('its sheet has the official name and all there is to know', () {
    List<String?> sheet(DateEntry entry) => [
      officialName(entry),
      nameBeside(entry),
      datesInFull(entry),
      ...dateFacts(entry, today: today),
    ];

    expect(sheet(pongal), [
      'Tamil Thai Pongal Day',
      'Its Tamil name',
      'Friday 15 January 2027',
      '3 days off, Friday 15 to Sunday 17 January',
    ]);
    expect(sheet(national), [
      'National Day',
      null,
      'Thursday 4 February 2027',
      'Take Friday off for 4 days',
    ]);
    expect(sheet(ramazan), [
      'Eid al-Fitr',
      null,
      'Wednesday 10 March 2027',
      'This date may still change',
    ]);
    expect(sheet(exam), [
      'O/L 2026',
      'General Certificate of Education (Ordinary Level) Examination - 2026',
      'Friday 11 to Saturday 19 December 2026',
      '6 exam days',
    ]);
    expect(sheet(closing), [
      'Marine Engineer',
      'Registrar General',
      'Friday 1 January 2027',
      'Applications close',
      '4 days left',
    ]);
    expect(sheet(cut), [
      'Load shedding at Home',
      null,
      'Saturday 2 January 2027',
      '19:00 to 20:00',
      'Group V',
    ]);
  });

  test('how far off it is, until it is over', () {
    String? countdown(DateEntry entry, DateTime today) =>
        dateCountdown(entry, today: today);

    expect(countdown(pongal, today), '18 days');
    expect(countdown(pongal, DateTime(2027, 1, 14)), 'Tomorrow');
    expect(countdown(pongal, DateTime(2027, 1, 15)), 'Today');
    expect(countdown(pongal, DateTime(2027, 1, 16)), isNull);
    expect(countdown(exam, DateTime(2026, 12, 16)), 'On now');
    expect(countdown(exam, DateTime(2026, 12, 20)), isNull);
    expect(countdown(closing, today), '4 days left');
    expect(countdown(closing, DateTime(2027)), 'Last day');
  });

  test('applications that close on the same day are counted', () {
    final january = bookOn(
      holidays: const [],
      items: [
        for (final post in ['Cook', 'Driver', 'Clerk'])
          vacancy(post, '2027-01-08', headline: post),
      ],
    ).month(DateTime(2027));

    expect(rowTitle(january.rows.single), '3 applications close');
    expect(rowTitle([january.entries.first]), 'Cook closes');
    expect(dayLabel(january, 8), 'Friday 8 January, 3 applications close');
  });

  test('what a year, a month and a day hold', () {
    final book = bookOn();
    final january = book.month(DateTime(2027));

    expect(yearNote(book.year(2027)), '25 holidays, 9 long weekends');
    expect(
      yearNote(
        bookOn(holidays: [holiday('2027-02-10', 'A Wednesday')]).year(2027),
      ),
      '1 holiday',
    );
    expect(yearNote(bookOn(holidays: const []).year(2026)), 'No holidays yet');
    expect(monthLabel(january), 'January, 2 holidays, 2 long weekends');
    expect(
      monthLabel(book.month(DateTime(2027, 6))),
      'June, 1 holiday, 1 long weekend',
    );
    expect(monthLabel(book.month(DateTime(2026, 10))), 'October');
    expect(dayLabel(january, 1), 'Friday 1 January');
    expect(
      dayLabel(january, 15),
      'Friday 15 January, Thai Pongal, long weekend',
    );
    expect(
      dayLabel(book.month(DateTime(2026, 12)), 28),
      'Monday 28 December, today',
    );
  });
}
