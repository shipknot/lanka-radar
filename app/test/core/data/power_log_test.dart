import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/power_log.dart';

import '../../helpers/fake_sources.dart';

void main() {
  DateTime at(int hour, [int minute = 0, int day = 20]) =>
      DateTime(2026, 10, day, hour, minute);

  Outage breakdown(DateTime reported) => Outage(
    kind: OutageKind.breakdown,
    customers: 3,
    shapes: const [
      [gampahaHome],
    ],
    time: reported,
  );

  Outage work({DateTime? until, String id = '7'}) => Outage(
    kind: OutageKind.maintenance,
    customers: 200,
    shapes: const [
      [gampahaHome],
    ],
    time: until ?? at(17),
    reason: 'Way Leaves',
    id: id,
  );

  /// The log after looks that each found what is listed with them.
  PowerLog after(
    Map<DateTime, List<Outage>> looks, {
    List<PlannedCut> slots = const [],
    PowerLog? log,
  }) {
    var last = log;
    for (final MapEntry(key: now, value: outages) in looks.entries) {
      last = PowerLog.after(
        last,
        home,
        now: now,
        outages: outages,
        slots: slots,
        slotsFrom: at(0, 0, now.day - 1),
      );
    }
    return last!;
  }

  List<(DateTime, DateTime)> spells(PowerLog log, DateTime now) => [
    for (final spell in log.spells(now)) (spell.from, spell.to),
  ];

  test('a breakdown counts from its report until it is first seen gone', () {
    final cut = breakdown(at(8, 34));
    final log = after({
      at(9): [cut],
      at(10): [cut],
      at(10, 50): const [],
    });

    expect(spells(log, at(12)), [(at(8, 34), at(10, 50))]);
    expect(log.off, isNull);
  });

  test('while it is listed it counts until now', () {
    final log = after({
      at(9): [breakdown(at(8, 34))],
    });

    expect(spells(log, at(9, 20)), [(at(8, 34), at(9, 20))]);
    expect(log.off, (at: at(8, 34), exact: true));
  });

  group('planned work, listed without a start', () {
    test('counts from when it was first seen, soon after a look '
        'without it', () {
      final log = after({
        at(8): const [],
        at(9, 5): [work()],
      });

      expect(log.off, (at: at(9, 5), exact: true));
    });

    test('may have begun long before the first look in a while', () {
      for (final looks in <Map<DateTime, List<Outage>>>[
        {
          at(9, 5): [work()],
        },
        {
          at(5): const [],
          at(9, 5): [work()],
        },
      ]) {
        expect(after(looks).off, (at: at(9, 5), exact: false));
      }
    });

    test('ends when it should, if that is before it was seen gone', () {
      final log = after({
        at(9): [work()],
        at(16, 30): [work()],
        at(17, 30): const [],
      });

      expect(spells(log, at(20)), [(at(9), at(17))]);
    });

    test('ends early when it is seen gone early, and goes on while it is '
        'listed past its end', () {
      expect(
        spells(
          after({
            at(9): [work()],
            at(11): const [],
          }),
          at(20),
        ),
        [(at(9), at(11))],
      );
      final late = after({
        at(9): [work()],
        at(17, 40): [work()],
      });
      expect(spells(late, at(17, 40)), [(at(9), at(17, 40))]);
      expect(late.off?.at, at(9));
    });
  });

  group('when the phone was off for hours', () {
    test('a cut without an end counts for an hour after it was last seen', () {
      final log = after({
        at(9): [breakdown(at(8, 34))],
        at(23): const [],
      });

      expect(spells(log, at(23)), [(at(8, 34), at(10))]);
      // Before the next look too.
      final unseen = after({
        at(9): [breakdown(at(8, 34))],
      });
      expect(spells(unseen, at(20)), [(at(8, 34), at(10))]);
    });

    test('planned work counts until it should end', () {
      final log = after({
        at(9): [work()],
      });

      expect(spells(log, at(23)), [(at(9), at(17))]);
    });

    test('a cut that is still listed went on all the time', () {
      final cut = breakdown(at(8, 34));
      final log = after({
        at(9): [cut],
        at(16): [cut],
      });

      expect(spells(log, at(16)), [(at(8, 34), at(16))]);
    });
  });

  test("load shedding counts by its schedule, once each slot's start has "
      'passed', () {
    final slots = [
      PlannedCut(id: 'a', start: at(14), end: at(15)),
      PlannedCut(id: 'b', start: at(20), end: at(21)),
    ];
    final log = after({
      at(13): const [],
      at(14, 10): const [],
      at(18): const [],
    }, slots: slots);

    expect(spells(log, at(18)), [(at(14), at(15))]);
    final during = after({at(14, 10): const []}, slots: slots);
    expect(spells(during, at(14, 10)), [(at(14), at(14, 10))]);
    expect(during.off, (at: at(14), exact: true));
    final begun = after({at(14): const []}, slots: slots);
    expect(begun.off, (at: at(14), exact: true));
  });

  test("load shedding that was called off doesn't count, before or after its "
      'start', () {
    final evening = PlannedCut(id: 'a', start: at(19, 30), end: at(20, 30));
    final before = after({at(18, 45): const []}, slots: [evening]);
    expect(spells(after({at(21): const []}, log: before), at(21)), isEmpty);

    final during = after({at(19, 40): const []}, slots: [evening]);
    expect(during.off, isNotNull);
    expect(spells(after({at(19, 50): const []}, log: during), at(21)), isEmpty);
  });

  test(
    "a schedule that wasn't read, or is from later on, calls nothing off",
    () {
      final during = after(
        {at(19, 40): const []},
        slots: [PlannedCut(id: 'a', start: at(19, 30), end: at(20, 30))],
      );
      final cut = [(at(19, 30), at(20, 30))];

      final unread = PowerLog.after(
        during,
        home,
        now: at(21),
        outages: const [],
      );
      expect(spells(unread, at(21)), cut);
      final later = after({at(9, 0, 23): const []}, log: during);
      expect(spells(later, at(9, 0, 23)), cut);
    },
  );

  test('knows whether the power was off at a time, and since when', () {
    final log = after({
      at(9): [work(until: at(12))],
      at(11): [work(until: at(12))],
      at(14): const [],
    });

    expect(log.offAt(at(11, 30)), (at: at(9), exact: false));
    expect(log.offAt(at(12)), (at: at(9), exact: false));
    expect(log.offAt(at(13)), isNull);
    expect(log.offAt(at(8)), isNull);
  });

  test("a cut that was over before it began, by the phone's clock, doesn't "
      'count', () {
    final log = after({
      at(10): [breakdown(at(10, 30))],
      at(10, 20): const [],
    });

    expect(spells(log, at(12)), isEmpty);
    expect(log.off, isNull);
  });

  test('cuts at the same time count once', () {
    final log = after({
      at(9): [breakdown(at(8)), work(until: at(12))],
      at(11): [work(until: at(12)), work(id: '8', until: at(15))],
      at(16): const [],
    });

    expect(spells(log, at(18)), [(at(8), at(15))]);
  });

  test('a day has the hours that fell on it, and none before the log', () {
    final log = after({
      at(22, 30, 18): [breakdown(at(22, 0, 18))],
      at(23, 45, 18): [breakdown(at(22, 0, 18))],
      at(1, 30, 19): const [],
      at(9, 0, 20): [breakdown(at(8, 0, 20))],
    });

    final days = log.lastDays(at(9, 30), count: 4);
    expect([for (final day in days) day.day.day], [17, 18, 19, 20]);
    expect(
      [for (final day in days) day.off],
      [
        null,
        const Duration(hours: 2),
        const Duration(minutes: 45),
        const Duration(minutes: 90),
      ],
    );
  });

  test('nobody knows about a day without a look, but for a cut seen later', () {
    final log = after({
      at(9, 0, 10): const [],
      at(9, 0, 14): [breakdown(at(20, 0, 12))],
    });

    expect(
      [for (final day in log.lastDays(at(9, 0, 15), count: 6)) day.off],
      [
        Duration.zero,
        null,
        const Duration(hours: 4),
        const Duration(hours: 24),
        const Duration(hours: 10),
        null,
      ],
    );
  });

  test('a place that moves, or changes its area, starts a new log', () {
    final log = after({
      at(9): [breakdown(at(8))],
      at(11): const [],
    });

    for (final moved in [
      home.copyWith(point: () => (lat: 7.1, lon: 80.0)),
      home.copyWith(
        area: () => const CebRegion(id: '37', name: 'Negombo'),
      ),
    ]) {
      final next = PowerLog.after(log, moved, now: at(12), outages: const []);
      expect(next.since, at(12));
      expect(next.cuts, isEmpty);
    }
    final renamed = PowerLog.after(
      log,
      home.copyWith(name: 'House'),
      now: at(12),
      outages: const [],
    );
    expect(renamed.since, at(9));
    expect(renamed.cuts, hasLength(1));
  });

  test('a cut is kept for 60 days', () {
    final log = after({
      DateTime(2026, 8, 1, 9): [breakdown(DateTime(2026, 8, 1, 8))],
      DateTime(2026, 8, 1, 11): const [],
      DateTime(2026, 9, 29, 9): const [],
    });
    expect(log.cuts, hasLength(1));

    final later = PowerLog.after(
      log,
      home,
      now: DateTime(2026, 10, 2, 9),
      outages: const [],
    );
    expect(later.cuts, isEmpty);
    expect(later.since, DateTime(2026, 8, 1, 9));
  });

  test('is kept as JSON, and anything else is no log', () {
    final log = after({
      at(9): [breakdown(at(8)), work()],
      at(11): [work()],
    });

    expect(PowerLog.fromJson(jsonDecode(jsonEncode(log.toJson()))), log);
    expect(PowerLog.fromJson(null), isNull);
    expect(PowerLog.fromJson(const {'spot': 'x'}), isNull);
  });
}
