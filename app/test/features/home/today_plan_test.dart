import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/today_plan.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// A Monday.
final monday = DateTime(2026, 12, 28);

/// Nine in the morning on it.
final nine = DateTime(2026, 12, 28, 9);

/// [days] after Monday, at [hour]:[minute].
DateTime at(int days, [int hour = 0, int minute = 0]) =>
    DateTime(2026, 12, 28 + days, hour, minute);

/// A notice of [age] days, first seen an hour ago when [fresh].
FeedItem notice(
  String id, {
  String topic = 'gazettes',
  String source = 'gazettes',
  int age = 1,
  bool fresh = false,
  int? closesIn,
  String headline = 'A notice',
  List<KeyNumber> numbers = const [],
  Map<String, Object?> data = const {},
}) => FeedItem(
  id: id,
  source: source,
  topic: topic,
  headlineEn: headline,
  published: at(-age),
  keyNumbers: numbers,
  data: {...data, if (closesIn != null) 'closes': isoDay(at(closesIn))},
  firstSeen: fresh ? nine.subtract(const Duration(hours: 1)) : at(-age, 10),
);

FeedItem job(String id, {required int closesIn}) =>
    notice(id, topic: 'jobs', age: 20, closesIn: closesIn);

/// The timetable of an exam on the days from [first] to [last].
FeedItem timetable(String name, {required int first, required int last}) =>
    notice(
      'exam-$name',
      topic: 'exams',
      age: 30,
      headline: 'G.C.E. $name Examination 2026',
      data: {
        'kind': 'timetable',
        'days': [for (var day = first; day <= last; day++) isoDay(at(day))],
      },
    );

const home = Place(id: 'home', name: 'Home');
const work = Place(id: 'work', name: 'Work');

Outage breakdown({int hour = 7}) => Outage(
  kind: OutageKind.breakdown,
  customers: 40,
  shapes: const [],
  time: at(0, hour),
);

/// Planned work with nothing to say when it began.
Outage planned({required int until}) => Outage(
  kind: OutageKind.maintenance,
  customers: 40,
  shapes: const [],
  time: at(0, until),
  id: 'work',
);

/// An hour of load shedding.
PlannedCut slot(int days, int hour, {String? id}) => PlannedCut(
  id: id ?? 'slot-$days-$hour',
  start: at(days, hour),
  end: at(days, hour + 1),
);

/// [name]'s price since [since] days from Monday, against 400 before.
(FuelNow, List<PricePoint>) fuel(String name, double price, {int since = 0}) =>
    (
      FuelNow(name: name, price: price, since: at(since), was: 400),
      [PricePoint(at(-90), 400), PricePoint(at(since), price)],
    );

/// Laugfs's cylinder at 5,995, up from 5,000.
GasTable laugfs({int since = 0}) => GasTable(
  sizes: const ['12.5 kg'],
  prices: const {
    'Colombo': [5995],
  },
  before: const {
    'Colombo': [5000],
  },
  since: at(since),
);

FeedItem litroList(String id, double price, {required int age}) => FeedItem(
  id: id,
  source: 'gas',
  topic: 'prices',
  headlineEn: 'Litro gas prices',
  published: at(-age),
  effective: at(-age),
  data: {
    'sizes': const ['12.5 kg'],
    'districts': {
      'Colombo': [price],
    },
  },
);

NowData numbers({
  List<(FuelNow, List<PricePoint>)> fuels = const [],
  List<HolidayNow> holidays = const [],
  List<PlaceCuts> places = const [],
  GasTable? laugfs,
  List<PricePoint> dollar = const [],
}) => NowData(
  fuel: [for (final (price, _) in fuels) price],
  fuelHistories: {for (final (price, points) in fuels) price.name: points},
  holidays: holidays,
  laugfs: laugfs,
  rateHistory: dollar,
  power: places.isEmpty ? null : PowerNow(places: places),
);

TodayPlan plan(
  List<FeedItem> items, {
  NowData now = const NowData(),
  DateTime? clock,
  Set<String>? picked,
  bool visited = true,
}) {
  final time = clock ?? nine;
  return planToday(
    HomeState(
      items: items,
      nowCard: now,
      newSince: visited ? at(0, 6) : null,
      picked: picked,
    ),
    PriceBook(
      now: now,
      items: items,
      today: DateTime(time.year, time.month, time.day),
    ),
    clock: time,
  );
}

/// What an entry is, in a word or two.
String say(TodayEntry? entry) => switch (entry) {
  null => 'nothing',
  CutNow(:final cuts) => 'cut at ${cuts.place.name}',
  CutAhead(:final cut, :final places, :final more) =>
    'shedding at ${places.join(' and ')} on ${cut.start.day}'
        '${more == 0 ? '' : ' and $more more'}',
  PriceChange(:final line) => line.name,
  Closing(:final item) => 'closing ${item.id}',
  MoreClosing(:final count) => '$count more closing',
  DaysOff(:final holidays, :final length) =>
    '${holidays.map((holiday) => holiday.name).join(' and ')}, $length off',
  ExamAhead(:final exam) => exam.name,
  NewInGazette(:final jobs, :final exams) => '$jobs jobs and $exams exams',
  NoticeEntry(:final item) => item.id,
};

List<String> sayAll(List<TodayEntry> entries) => entries.map(say).toList();

void main() {
  group('what leads', () {
    // Everything at once; each test takes away what led before it.
    final lateSlot = slot(0, 19);
    final tomorrow = slot(1, 18);
    final petrol = numbers(fuels: [fuel('Petrol 92', 370)]);
    final pongal = HolidayNow(day: at(3), name: 'Tamil Thai Pongal Day');
    final marine = job('marine', closesIn: 4);
    final exam = timetable('Ordinary Level', first: 5, last: 9);
    final order = notice('order', fresh: true);

    test('a power cut on now, over everything', () {
      final today = plan(
        [order, marine, exam],
        now: numbers(
          fuels: [fuel('Petrol 92', 370)],
          holidays: [pongal],
          places: [
            PlaceCuts(
              place: home,
              outages: [breakdown()],
              ahead: [lateSlot, tomorrow],
            ),
          ],
        ),
      );

      expect(say(today.lead), 'cut at Home');
      expect(sayAll(today.coming), [
        'Petrol 92',
        'shedding at Home on 28 and 1 more',
        'closing marine',
        'Tamil Thai Pongal Day, 1 off',
        'O/L 2026',
      ]);
      expect(sayAll(today.notices), ['order']);
    });

    test('then a price that changed', () {
      final today = plan(
        [order, marine, exam],
        now: numbers(
          fuels: [fuel('Petrol 92', 370)],
          holidays: [pongal],
          places: [
            PlaceCuts(place: home, ahead: [lateSlot, tomorrow]),
          ],
        ),
      );

      expect(say(today.lead), 'Petrol 92');
      expect(sayAll(today.coming).first, 'shedding at Home on 28 and 1 more');
    });

    test('then load shedding later today, with the next one as a row', () {
      final today = plan(
        [order, marine, exam],
        now: numbers(
          holidays: [pongal],
          places: [
            PlaceCuts(place: home, ahead: [lateSlot, tomorrow]),
          ],
        ),
      );

      expect(say(today.lead), 'shedding at Home on 28');
      expect(sayAll(today.coming).first, 'shedding at Home on 29');
    });

    test('then the next closing date, over load shedding tomorrow', () {
      final today = plan(
        [order, marine, exam],
        now: numbers(
          holidays: [pongal],
          places: [
            PlaceCuts(place: home, ahead: [tomorrow]),
          ],
        ),
      );

      expect(say(today.lead), 'closing marine');
      expect(sayAll(today.coming), [
        'shedding at Home on 29',
        'Tamil Thai Pongal Day, 1 off',
        'O/L 2026',
      ]);
    });

    test('then a holiday within three days', () {
      final today = plan([order, exam], now: numbers(holidays: [pongal]));

      expect(say(today.lead), 'Tamil Thai Pongal Day, 1 off');
      expect(sayAll(today.coming), ['O/L 2026']);
    });

    test('then an exam that starts within a week', () {
      final later = HolidayNow(day: at(4), name: 'Christmas Day');
      final today = plan([order, exam], now: numbers(holidays: [later]));

      expect(say(today.lead), 'O/L 2026');
      expect(sayAll(today.coming), ['Christmas Day, 3 off']);
    });

    test('then load shedding tomorrow, over a notice', () {
      final today = plan(
        [order],
        now: numbers(
          places: [
            PlaceCuts(place: home, ahead: [tomorrow]),
          ],
        ),
      );

      expect(say(today.lead), 'shedding at Home on 29');
      expect(sayAll(today.notices), ['order']);
    });

    test('else the newest notice, which has no second row', () {
      final today = plan([
        notice('newest', fresh: true),
        notice('second', age: 2, fresh: true),
        notice('old', age: 9),
      ]);

      expect(say(today.lead), 'newest');
      expect(today.coming, isEmpty);
      expect(sayAll(today.notices), ['second']);
    });

    test('and nothing without anything, or anything that is followed', () {
      expect(plan(const []).lead, isNull);
      expect(plan([order], picked: const {}).lead, isNull);
    });

    test('a price for someone who follows none is no news', () {
      final today = plan([order], now: petrol, picked: {'gazettes'});

      expect(say(today.lead), 'order');
      expect(today.coming, isEmpty);
    });
  });

  group('since when the power is off', () {
    /// Told at half past six of a place read at four, off since nine for work
    /// that goes on [until].
    OffSince? off({required int until, required int shedding}) {
      final today = plan(
        const [],
        now: numbers(
          places: [
            PlaceCuts(
              place: home,
              outages: [planned(until: until)],
              off: (at: at(0, 9), exact: false),
              checked: at(0, 16),
              ahead: [slot(0, shedding)],
            ),
          ],
        ),
        clock: at(0, 18, 30),
      );
      return (today.lead! as CutNow).cuts.off;
    }

    test('load shedding that began after the last look has its own start', () {
      expect(off(until: 17, shedding: 18), (at: at(0, 18), exact: true));
    });

    test('but not when the power was off until then', () {
      expect(off(until: 18, shedding: 18), (at: at(0, 9), exact: false));
    });
  });

  group('prices', () {
    test('are news for three days', () {
      String lead(int since) => say(
        plan([
          notice('order'),
        ], now: numbers(fuels: [fuel('Petrol 92', 370, since: since)])).lead,
      );

      expect(lead(0), 'Petrol 92');
      expect(lead(-2), 'Petrol 92');
      expect(lead(-3), 'order');
    });

    test('come fuel first, then gas, then a dollar that moved', () {
      final dollar = [
        PricePoint(at(-8), 320),
        PricePoint(at(-7), 320),
        PricePoint(at(0), 330),
      ];
      final today = plan(
        [
          notice(
            'rates-usd-lkr',
            topic: 'rates',
            source: 'rates',
            age: 0,
            fresh: true,
          ),
          litroList('gas-new', 4600, age: 1),
          litroList('gas-old', 4365, age: 40),
        ],
        now: numbers(
          fuels: [
            fuel('Petrol 92', 400, since: -60),
            fuel('Petrol 95', 380, since: -1),
            fuel('Diesel', 420, since: -1),
          ],
          laugfs: laugfs(since: -2),
          dollar: dollar,
        ),
      );

      expect(say(today.lead), 'Petrol 95');
      expect((today.lead! as PriceChange).others, ['Diesel']);
      expect(sayAll(today.coming), ['Litro gas', 'Laugfs gas', 'US dollar']);
      // Their notices would say it again.
      expect(today.notices, isEmpty);
    });

    test('a dollar moves every day: only what the feed calls news is', () {
      final today = plan(
        [notice('order')],
        now: numbers(
          dollar: [PricePoint(at(-7), 333), PricePoint(at(0), 333.5)],
        ),
      );

      expect(say(today.lead), 'order');
      expect(today.coming, isEmpty);
    });

    test('the gazette of a fuel change told already is left out', () {
      final gazette = notice(
        'fuel-gazette',
        topic: 'prices',
        age: 0,
        fresh: true,
        numbers: const [
          KeyNumber(label: 'Lanka Petrol 92 Octane', value: 370, unit: 'LKR'),
        ],
      );
      final now = numbers(fuels: [fuel('Petrol 92', 370)]);

      expect(plan([gazette], now: now).notices, isEmpty);
      expect(say(plan([gazette]).lead), 'fuel-gazette');
    });
  });

  group('closing dates', () {
    test('count from today to a week away, soonest first', () {
      final today = plan([
        job('past', closesIn: -1),
        job('week', closesIn: 7),
        job('later', closesIn: 8),
        job('today', closesIn: 0),
      ]);

      expect(say(today.lead), 'closing today');
      expect(sayAll(today.coming), ['closing week']);
    });

    test('of two on a day, the newer is first, as in Notices', () {
      final today = plan([
        notice('older', topic: 'jobs', age: 20, closesIn: 3),
        notice('newer', topic: 'jobs', age: 10, closesIn: 3),
      ]);

      expect(say(today.lead), 'closing newer');
      expect(sayAll(today.coming), ['closing older']);
    });

    test('have two rows at most: more are counted', () {
      final jobs = [
        for (var day = 1; day <= 6; day++) job('$day', closesIn: day),
      ];

      expect(sayAll(plan(jobs.take(3).toList()).coming), [
        'closing 2',
        'closing 3',
      ]);
      expect(sayAll(plan(jobs).coming), ['closing 2', '4 more closing']);
      expect(plan(jobs).notices, isEmpty);
    });

    test('are not told again as a notice', () {
      final today = plan([
        notice('vacancy', topic: 'jobs', fresh: true, closesIn: 5),
        notice('seen', age: 6),
      ]);

      expect(say(today.lead), 'closing vacancy');
      expect(sayAll(today.notices), ['seen']);
      expect(today.fresh, 0);
      // The vacancy itself came since the last visit.
      expect(today.quiet, isFalse);
    });

    test('of topics not followed are left out', () {
      final today = plan(
        [job('marine', closesIn: 4), notice('order')],
        picked: {'gazettes'},
      );

      expect(say(today.lead), 'order');
      expect(today.coming, isEmpty);
    });
  });

  group('days off', () {
    test('take the whole long weekend, and lead from three days before it', () {
      // Monday to Friday; the day off after the weekend is a Monday.
      final monday = HolidayNow(day: at(7), name: 'Duruthu Poya');
      final now = numbers(holidays: [monday]);

      expect(
        say(plan([notice('order')], now: now, clock: at(2, 9)).lead),
        'Duruthu Poya, 3 off',
      );
      expect(
        say(plan([notice('order')], now: now, clock: at(1, 9)).lead),
        'order',
      );
      expect(
        sayAll(plan([notice('order')], now: now, clock: at(1, 9)).coming),
        ['Duruthu Poya, 3 off'],
      );
    });

    test('a week away are only in the numbers', () {
      final now = numbers(
        holidays: [HolidayNow(day: at(9), name: 'Duruthu Poya')],
      );

      expect(plan([notice('order')], now: now).coming, isEmpty);
    });

    test('two holidays side by side are one entry', () {
      final now = numbers(
        holidays: [
          HolidayNow(day: at(1), name: "New Year's Eve"),
          HolidayNow(day: at(2), name: "New Year's Day"),
          HolidayNow(day: at(3), name: 'The day after'),
        ],
      );

      expect(
        say(plan(const [], now: now).lead),
        "New Year's Eve and New Year's Day and The day after, 3 off",
      );
    });

    test('yesterday is over, though it was read then', () {
      final now = numbers(
        holidays: [
          HolidayNow(day: at(-1), name: 'Christmas Day'),
          HolidayNow(day: at(2), name: 'Duruthu Poya'),
        ],
      );

      expect(say(plan(const [], now: now).lead), 'Duruthu Poya, 1 off');
    });
  });

  test('an exam that is on is a row until its last day, and never leads', () {
    final exam = timetable('Advanced Level', first: -10, last: 2);

    final today = plan([notice('order'), exam]);
    expect(say(today.lead), 'order');
    expect(sayAll(today.coming), ['A/L 2026']);

    expect(plan([exam], clock: at(3, 9)).coming, isEmpty);
  });

  test('a cut last seen long ago is only told until its end', () {
    TodayPlan when(Outage outage, int hour) => plan(
      [notice('order')],
      now: numbers(
        places: [
          PlaceCuts(place: home, outages: [outage], checked: at(0, 8)),
        ],
      ),
      clock: at(0, hour),
    );
    final work = Outage(
      kind: OutageKind.maintenance,
      customers: 40,
      shapes: const [],
      time: at(0, 17),
    );

    // Nobody says when a breakdown ends: seen at eight, it is news until ten.
    expect(say(when(breakdown(), 9).lead), 'cut at Home');
    expect(when(breakdown(), 9).until, at(0, 10));
    expect(say(when(breakdown(), 10).lead), 'order');

    expect(say(when(work, 16).lead), 'cut at Home');
    expect(when(work, 16).until, at(0, 17));
    expect(say(when(work, 17).lead), 'order');
  });

  group('load shedding', () {
    test('is judged by the clock, whenever it was read', () {
      final now = numbers(
        places: [
          PlaceCuts(place: home, ahead: [slot(0, 10)]),
        ],
      );
      TodayPlan when(int hour, int minute) =>
          plan([notice('order')], now: now, clock: at(0, hour, minute));

      expect(say(when(9, 59).lead), 'shedding at Home on 28');
      expect(say(when(10, 0).lead), 'cut at Home');
      expect(say(when(11, 0).lead), 'order');
      expect(when(9, 59).until, at(0, 10));
      expect(when(10, 0).until, at(0, 11));
      expect(when(11, 0).until, at(1));
    });

    test('read while it was on ends by the clock too', () {
      final now = numbers(
        places: [
          PlaceCuts(place: home, outages: [slot(0, 8).asOutage]),
        ],
      );

      expect(
        say(plan(const [], now: now, clock: at(0, 8, 30)).lead),
        'cut at Home',
      );
      expect(plan(const [], now: now).lead, isNull);
    });

    test('at two places at once is one entry', () {
      final evening = slot(0, 19, id: 'same');
      final today = plan(
        const [],
        now: numbers(
          places: [
            PlaceCuts(place: home, ahead: [evening]),
            PlaceCuts(place: work, ahead: [evening, slot(2, 9)]),
          ],
        ),
      );

      expect(say(today.lead), 'shedding at Home and Work on 28');
      expect(sayAll(today.coming), ['shedding at Work on 30']);
    });
  });

  test('a second place without power is the first row', () {
    final today = plan(
      [job('marine', closesIn: 4)],
      now: numbers(
        places: [
          PlaceCuts(place: home, outages: [breakdown()]),
          PlaceCuts(place: work, outages: [breakdown(hour: 8)]),
        ],
      ),
    );

    expect(say(today.lead), 'cut at Home');
    expect(sayAll(today.coming), ['cut at Work', 'closing marine']);
  });

  group('notices', () {
    test('are those new since the last visit, a gazette as one', () {
      final today = plan([
        notice('order', fresh: true),
        notice('vote', fresh: true, data: const {'group': 'elections'}),
        for (final (index, topic) in ['jobs', 'jobs', 'exams'].indexed)
          notice(
            'weekly-$index',
            source: 'weekly',
            topic: topic,
            age: 3,
            fresh: true,
            data: {'week': isoDay(at(-3))},
          ),
        notice('older', age: 5, fresh: true),
        notice('seen', age: 6),
      ]);

      expect(say(today.lead), 'order');
      expect(sayAll(today.notices), ['2 jobs and 1 exams', 'older']);
      expect(today.fresh, 2);
      expect(today.quiet, isFalse);
    });

    test('are the latest few after the only new one', () {
      final today = plan([
        notice('order', fresh: true),
        notice('seen', age: 6),
        notice('earlier', age: 7),
      ]);

      expect(say(today.lead), 'order');
      expect(sayAll(today.notices), ['seen', 'earlier']);
      expect(today.fresh, 0);
      expect(today.quiet, isFalse);
    });

    test('are the latest few when none is new, without elections and weekly '
        'gazettes', () {
      final today = plan([
        notice('vote', data: const {'group': 'elections'}),
        notice('weekly', source: 'weekly', topic: 'jobs'),
        for (var index = 0; index < 9; index++)
          notice('$index', age: index + 1),
      ]);

      expect(say(today.lead), '0');
      expect(sayAll(today.notices), ['1', '2', '3', '4']);
      expect(today.fresh, 0);
      expect(today.quiet, isTrue);
    });

    test('are never new on a fresh install', () {
      final today = plan([notice('order', fresh: true)], visited: false);

      expect(say(today.lead), 'order');
      expect(today.fresh, 0);
      // It wouldn't be true to say that nothing is new.
      expect(today.quiet, isFalse);
    });
  });

  test('a busy day has seven rows, two of them for what is new', () {
    final today = plan(
      [
        for (var index = 0; index < 5; index++) notice('$index', fresh: true),
        for (var day = 1; day <= 6; day++) job('job $day', closesIn: day),
        timetable('Ordinary Level', first: 5, last: 9),
      ],
      now: numbers(
        fuels: [fuel('Petrol 92', 370)],
        laugfs: laugfs(),
        holidays: [HolidayNow(day: at(2), name: 'Duruthu Poya')],
        places: [
          PlaceCuts(place: home, outages: [breakdown()]),
          PlaceCuts(place: work, ahead: [slot(1, 9)]),
        ],
      ),
    );

    expect(today.coming, hasLength(5));
    expect(sayAll(today.notices), ['0', '1']);
    expect(today.fresh, 5);
  });
}
