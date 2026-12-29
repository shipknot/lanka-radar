import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/calendar.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/dates/date_events.dart';

import '../../helpers/fake_sources.dart' show home;
import '../../helpers/sample_dates.dart';
import 'dates_book_test.dart' show bookOn;

void main() {
  test('a holiday goes into the calendar alone, or with all its days off', () {
    final april = bookOn().month(DateTime(2027, 4));
    final august = bookOn().month(DateTime(2027, 8));

    expect(calendarEvents(april.entries.first), [
      (
        'Add to calendar',
        CalendarEvent(
          title: "Sinhala and Tamil New Year's Eve",
          first: DateTime(2027, 4, 13),
          last: DateTime(2027, 4, 13),
        ),
      ),
    ]);
    expect(calendarEvents(august.entries.last), [
      (
        'Add to calendar',
        CalendarEvent(
          title: 'Nikini Full Moon Poya Day',
          first: DateTime(2027, 8, 16),
          last: DateTime(2027, 8, 16),
        ),
      ),
      (
        'Add all 3 days off',
        CalendarEvent(
          title: 'Long weekend',
          first: DateTime(2027, 8, 14),
          last: DateTime(2027, 8, 16),
          description: 'Milad-Un-Nabi, Nikini Full Moon Poya Day',
        ),
      ),
    ]);
  });

  test('an exam from its first day to its last, a closing date, and load '
      'shedding by the hour', () {
    final december = bookOn(items: [sampleExam]).month(DateTime(2026, 12));
    final january = bookOn(
      holidays: const [],
      items: [vacancy('a', '2027-01-01', headline: 'Marine Engineer')],
      power: PowerNow(
        places: [
          PlaceCuts(place: home, ahead: [shedding(DateTime(2027, 1, 2, 19))]),
        ],
      ),
    ).month(DateTime(2027));

    expect(
      [
        for (final entry in [december.entries.first, ...january.entries])
          calendarEvents(entry).single.$2,
      ],
      [
        CalendarEvent(
          title: 'O/L 2026',
          first: DateTime(2026, 12, 11),
          last: DateTime(2026, 12, 19),
          description: sampleExam.headlineEn,
        ),
        CalendarEvent(
          title: 'Applications close: Marine Engineer',
          first: DateTime(2027),
          last: DateTime(2027),
          description: 'Registrar General',
        ),
        CalendarEvent(
          title: 'Load shedding at Home',
          first: DateTime(2027, 1, 2, 19),
          last: DateTime(2027, 1, 2, 20),
          description: 'Group V',
          allDay: false,
        ),
      ],
    );
  });
}
