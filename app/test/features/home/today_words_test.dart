import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/features/home/today_plan.dart';
import 'package:lanka_radar/features/home/today_words.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// A Monday, at 14:30.
final now = DateTime(2026, 12, 28, 14, 30);
final today = DateTime(2026, 12, 28);

DateTime at(int days, [int hour = 0, int minute = 0]) =>
    DateTime(2026, 12, 28 + days, hour, minute);

/// A breakdown reported at [time], or a planned cut from [from] until [time].
Outage outage(
  OutageKind kind, {
  DateTime? time,
  DateTime? from,
  String? reason,
}) => Outage(
  kind: kind,
  customers: 1,
  shapes: const [],
  time: time,
  from: from,
  reason: reason,
);

PriceChange price(
  double before,
  double after, {
  int since = 0,
  bool steps = true,
  List<String> others = const [],
}) {
  final points = [PricePoint(at(-7), before), PricePoint(at(since), after)];
  return PriceChange(
    PriceLine(
      id: 'price',
      name: 'Petrol 92',
      unit: 'a litre',
      icon: AppIcons.fuel,
      points: points,
      steps: steps,
      move: steps
          ? PriceMove.held(points, today: today)
          : PriceMove.weekly(points, today: today),
    ),
    page: PricePage.fuel,
    others: others,
  );
}

ExamDates exam(int first, int last) => ExamDates(
  item: FeedItem(
    id: 'exam',
    source: 'exams',
    topic: 'exams',
    headlineEn: 'An exam',
    published: at(-30),
  ),
  name: 'O/L 2026',
  days: [at(first), at(last)],
);

void main() {
  test('how many more applications close', () {
    expect(moreClosing(1), '1 more application closes this week');
    expect(moreClosing(11), '11 more applications close this week');
  });

  test('how a price changed and since when', () {
    expect(priceTitle(price(394, 364)), 'Petrol 92 is down Rs 30');
    expect(priceTitle(price(394, 399.5)), 'Petrol 92 is up Rs 5.50');
    expect(priceSince(price(1, 2), today: today), 'Since today');
    expect(priceSince(price(1, 2, since: -1), today: today), 'Since yesterday');
    expect(
      priceSince(price(1, 2, since: -2), today: today),
      'Since Saturday 26 December',
    );
    expect(priceSince(price(1, 2, since: 1), today: today), 'From tomorrow');
    expect(
      priceSince(price(1, 2, since: 4), today: today),
      'From Friday 1 January',
    );
    expect(
      alsoChanged(price(1, 2, others: ['Petrol 95', 'Diesel'])),
      'Also changed: Petrol 95 and Diesel',
    );
  });

  test('how far the dollar went in a week', () {
    expect(
      priceTitle(price(333.5, 340.67, steps: false)),
      'The dollar is up Rs 7.17 in a week',
    );
    expect(
      priceTitle(price(340, 330, steps: false)),
      'The dollar is down Rs 10 in a week',
    );
  });

  test('days off', () {
    DaysOff off(List<String> names, {int length = 1}) => DaysOff(
      [for (final name in names) HolidayNow(day: at(4), name: name)],
      first: at(4),
      length: length,
    );

    final poya = off(['Duruthu Full Moon Poya Day'], length: 3);
    expect(daysOffName(poya), 'Duruthu Poya');
    expect(daysOffWhen(poya), 'Friday 1 January, 3 days off');
    final vesak = off([
      'Vesak Full Moon Poya Day',
      'Day following Vesak Full Moon Poya Day',
    ], length: 4);
    expect(daysOffName(vesak), 'Vesak Poya and Day after Vesak');
    expect(daysOffWhen(off(['Christmas Day'])), 'Friday 1 January');
  });

  test('when an exam starts or ends', () {
    expect(examWhen(exam(4, 9), today: today), 'Starts Friday 1 January');
    expect(examWhen(exam(1, 9), today: today), 'Starts tomorrow');
    expect(examWhen(exam(0, 9), today: today), 'Starts today');
    expect(examWhen(exam(-3, 1), today: today), 'Until Tuesday 29 December');
    expect(examWhen(exam(-3, 0), today: today), 'Ends today');
  });

  test('what is new in a weekly gazette', () {
    String fresh(int jobs, int exams) =>
        newInGazette(NewInGazette(at(-24), jobs: jobs, exams: exams));

    expect(fresh(6, 0), '6 new jobs');
    expect(fresh(1, 0), '1 new job');
    expect(fresh(0, 1), '1 new exam');
    expect(fresh(0, 2), '2 new exams');
    expect(fresh(6, 1), '6 new jobs, 1 exam');
    expect(fresh(1, 3), '1 new job, 3 exams');
    expect(gazetteOf(at(-24), today: today), 'Gazette of 4 December');
  });

  test('load shedding to come', () {
    final cut = PlannedCut(id: 'a', start: at(1, 18, 30), end: at(1, 19, 30));
    final ahead = CutAhead(cut, places: const ['Home', 'Work'], more: 2);

    expect(cutAheadTitle(ahead), 'Load shedding at Home and Work');
    expect(
      cutAheadWhen(ahead, now: now),
      'Tomorrow 18:30 to 19:30, and 2 more this week',
    );
    expect(
      cutAheadWhen(CutAhead(cut, places: const ['Home']), now: now),
      'Tomorrow 18:30 to 19:30',
    );
    expect(startsIn(cut, now: at(1, 14, 32)), 'In 3 h 58 m');
  });

  test('a cut that is on, in one line', () {
    final work = outage(OutageKind.maintenance, time: at(0, 17));
    PlaceCuts cuts(Outage outage, OffSince? off) => PlaceCuts(
      place: const Place(id: 'home', name: 'Home'),
      outages: [outage],
      off: off,
    );

    expect(
      offLine(cuts(work, (at: at(0, 9, 5), exact: true)), now: now),
      'Off since 09:05, back by 17:00',
    );
    expect(
      offLine(cuts(work, (at: at(0, 9, 5), exact: true)), now: at(0, 18)),
      'Off since 09:05, was due by 17:00',
    );
    expect(
      offLine(
        cuts(outage(OutageKind.breakdown), (at: at(0, 12, 20), exact: true)),
        now: now,
      ),
      'Off since 12:20',
    );
    expect(offLine(cuts(work, null), now: now), 'Back by 17:00');
    expect(offLine(cuts(outage(OutageKind.breakdown), null), now: now), isNull);
  });

  test('a span of time', () {
    expect(span(const Duration(seconds: 20)), '1 m');
    expect(span(const Duration(minutes: 45)), '45 m');
    expect(span(const Duration(minutes: 60)), '1 h');
    expect(span(const Duration(hours: 26, minutes: 5)), '26 h 5 m');
  });
}
