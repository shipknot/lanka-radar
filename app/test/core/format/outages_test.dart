import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/outages.dart';

void main() {
  final now = DateTime(2026, 10, 20, 12);

  PlannedCut cut(DateTime start, DateTime end) =>
      PlannedCut(id: '1', start: start, end: end);

  test('a cut to come says its day and hours', () {
    final tonight = cut(
      DateTime(2026, 10, 20, 19, 30),
      DateTime(2026, 10, 20, 20, 30),
    );

    expect(cutDay(tonight, now: now), 'Today');
    expect(cutHours(tonight), '19:30 to 20:30');
    expect(cutTimes(tonight, now: now), 'Today 19:30 to 20:30');
    expect(
      cutDay(
        cut(DateTime(2026, 10, 21, 16, 30), DateTime(2026, 10, 21, 17, 30)),
        now: now,
      ),
      'Tomorrow',
    );
    expect(
      cutTimes(
        cut(DateTime(2026, 10, 25, 9), DateTime(2026, 10, 25, 17)),
        now: now,
      ),
      'Sun 25 Oct 09:00 to 17:00',
    );
  });

  test('a cut across midnight starts on its day', () {
    expect(
      cutTimes(
        cut(DateTime(2026, 10, 20, 22), DateTime(2026, 10, 21, 2)),
        now: now,
      ),
      'Today 22:00 to 02:00',
    );
  });

  group('why the power is off, in plain words', () {
    Outage work(String? reason, {DateTime? from}) => Outage(
      kind: OutageKind.maintenance,
      customers: 211,
      shapes: const [],
      time: DateTime(2026, 10, 20, 17),
      reason: reason,
      from: from,
    );
    final breakdown = Outage(
      kind: OutageKind.breakdown,
      customers: 1,
      shapes: const [],
      time: DateTime(2026, 10, 20, 9, 24),
    );

    test('under the answer, with planned work called that', () {
      expect(
        cutWhy(work('Way Leaves')),
        'Planned: trees being cut near the lines',
      );
      expect(cutWhy(work('Maintenance')), 'Planned: work on the lines');
      expect(cutWhy(work('Augmentation')), 'Planned: lines being upgraded');
      expect(
        cutWhy(work('Breakdown (Distribution)')),
        'A breakdown being repaired',
      );
      expect(cutWhy(breakdown), 'A breakdown');
      expect(
        cutWhy(work('Load shedding', from: DateTime(2026, 10, 20, 16))),
        'Load shedding',
      );
      // Two jobs on the same lines, and a reason not seen before.
      expect(
        cutWhy(work('Maintenance, Way Leaves')),
        'Planned: work on the lines and trees being cut near the lines',
      );
      expect(cutWhy(work('SAFETY CLEARANCE')), 'Planned: safety clearance');
      expect(cutWhy(work(null)), 'Planned work');
    });

    test('and how many more cuts there are', () {
      expect(cutsWhy([breakdown]), 'A breakdown');
      expect(
        cutsWhy([breakdown, work(null), work(null)]),
        'A breakdown, and 2 more',
      );
    });

    test('in a list, with how many homes', () {
      expect(cutTitle(work('Way Leaves')), 'Trees being cut, 211 homes');
      expect(cutTitle(breakdown), 'Breakdown, 1 home');
      expect(homes(5513), '5,513 homes');
    });

    test('in a sentence, with its time', () {
      expect(outageSentence(breakdown), 'A breakdown since 09:24');
      expect(
        outageSentence(work('Way Leaves')),
        'Trees being cut near the lines until 17:00',
      );
    });
  });

  group('since when a place is without power, and until when', () {
    final work = Outage(
      kind: OutageKind.maintenance,
      customers: 211,
      shapes: const [],
      time: DateTime(2026, 10, 20, 17),
    );
    final breakdown = Outage(
      kind: OutageKind.breakdown,
      customers: 1,
      shapes: const [],
      time: DateTime(2026, 10, 20, 9, 24),
    );
    PlaceCuts at(List<Outage> outages, {DateTime? off, bool exact = true}) =>
        PlaceCuts(
          place: const Place(id: 'home', name: 'Home'),
          outages: outages,
          off: off == null ? null : (at: off, exact: exact),
        );
    final nine = DateTime(2026, 10, 20, 9);

    test('as far as that is known', () {
      expect(offSince(at([work], off: nine), now: now), 'Off since 09:00');
      expect(
        offSince(at([work], off: nine, exact: false), now: now),
        'First seen 09:00',
      );
      expect(
        offSince(at([breakdown], off: breakdown.time), now: now),
        'Reported 09:24',
      );
      expect(offSince(at(const []), now: now), isNull);
    });

    test('unless nobody says when it is back', () {
      expect(backBy(at([work]), now: now), 'Back by 17:00');
      expect(
        backBy(at([work]), now: DateTime(2026, 10, 20, 18)),
        'Was due by 17:00',
      );
      expect(backBy(at([work, breakdown]), now: now), isNull);
    });
  });

  test('where a cut near a place is', () {
    String place(double km, double turn) => cutPlace(
      NearbyCut(
        const Outage(kind: OutageKind.breakdown, customers: 1, shapes: []),
        km: km,
        turn: turn,
      ),
    );

    expect(place(4.1, 0.875), '4 km north-west');
    expect(place(0.44, 0.24), '400 m east');
    expect(place(0.03, 0.5), '100 m south');
    expect(place(0.97, 0.99), '1 km north');
  });

  test('a time says its day when it is another', () {
    expect(timeOn(DateTime(2026, 10, 20, 17), now: now), '17:00');
    expect(timeOn(DateTime(2026, 10, 19, 17), now: now), '17:00 yesterday');
    expect(timeOn(DateTime(2026, 10, 21, 6), now: now), '06:00 tomorrow');
    expect(timeOn(DateTime(2026, 10, 25, 6), now: now), '06:00 on 25 Oct');
  });

  test('hours without power, to the nearest half', () {
    expect(hoursOff(const Duration(seconds: 20)), '1 minute');
    expect(hoursOff(const Duration(minutes: 1)), '1 minute');
    expect(hoursOff(const Duration(minutes: 45)), '45 minutes');
    expect(hoursOff(const Duration(minutes: 62)), '1 hour');
    expect(hoursOff(const Duration(minutes: 95)), '1.5 hours');
    expect(hoursOff(const Duration(hours: 6, minutes: 10)), '6 hours');
  });
}
