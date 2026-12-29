import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';

import 'fake_branch.dart';

HolidayNow holiday(
  String day,
  String name, {
  String? tamil,
  bool tentative = false,
}) => HolidayNow(
  day: DateTime.parse(day),
  name: name,
  tamil: tamil,
  tentative: tentative,
);

/// An exam's timetable, with the days read off it.
FeedItem timetable(
  String id,
  String title,
  String published,
  List<String> days,
) => FeedItem(
  id: id,
  source: 'exams',
  topic: 'exams',
  headlineEn: title,
  published: DateTime.parse(published),
  data: {'kind': 'timetable', 'days': days},
);

/// A post in the weekly gazette, and the last day to apply for it.
FeedItem vacancy(
  String id,
  String closes, {
  String headline = 'Post of Cook',
}) => FeedItem.fromJson(
  notice(id, '2026-12-04', headline: headline, closes: closes),
);

/// Load shedding of group V, for an hour from [start].
PlannedCut shedding(DateTime start) => PlannedCut(
  id: start.toIso8601String(),
  group: 'V',
  start: start,
  end: start.add(const Duration(hours: 1)),
);

/// The last holidays of 2026 and all of 2027's, three of which still wait for
/// the moon.
final sampleHolidays = [
  holiday('2026-11-08', 'Deepavali'),
  holiday('2026-11-24', 'Il Full Moon Poya Day'),
  holiday('2026-12-23', 'Unduvap Full Moon Poya Day'),
  holiday('2026-12-25', 'Christmas Day'),
  holiday('2027-01-15', 'Tamil Thai Pongal Day', tamil: 'Its Tamil name'),
  holiday('2027-01-22', 'Duruthu Full Moon Poya Day'),
  holiday('2027-02-04', 'National Day'),
  holiday('2027-02-20', 'Navam Full Moon Poya Day'),
  holiday('2027-03-06', 'Mahasivarathri Day'),
  holiday('2027-03-10', 'Eid al-Fitr', tentative: true),
  holiday('2027-03-22', 'Madin Full Moon Poya Day'),
  holiday('2027-03-26', 'Good Friday'),
  holiday('2027-04-13', "Sinhala and Tamil New Year's Eve"),
  holiday('2027-04-14', "Sinhala and Tamil New Year's Day"),
  holiday('2027-04-20', 'Bak Full Moon Poya Day'),
  holiday('2027-05-01', 'May Day'),
  holiday('2027-05-17', 'Eid al-Adha', tentative: true),
  holiday('2027-05-19', 'Vesak Full Moon Poya Day'),
  holiday('2027-05-20', 'Day after Vesak Full Moon Poya Day'),
  holiday('2027-06-18', 'Poson Full Moon Poya Day'),
  holiday('2027-07-18', 'Esala Full Moon Poya Day'),
  holiday('2027-08-15', 'Milad-Un-Nabi', tentative: true),
  holiday('2027-08-16', 'Nikini Full Moon Poya Day'),
  holiday('2027-09-15', 'Binara Full Moon Poya Day'),
  holiday('2027-10-15', 'Vap Full Moon Poya Day'),
  holiday('2027-10-28', 'Deepavali'),
  holiday('2027-11-13', 'Il Full Moon Poya Day'),
  holiday('2027-12-13', 'Unduvap Full Moon Poya Day'),
  holiday('2027-12-25', 'Christmas Day'),
];

/// O/L 2026, six days of it.
final sampleExam = timetable(
  'exam-2479',
  'General Certificate of Education (Ordinary Level) Examination - 2026',
  '2026-10-12',
  [
    '2026-12-11',
    '2026-12-12',
    '2026-12-14',
    '2026-12-15',
    '2026-12-17',
    '2026-12-19',
  ],
);
