import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';

import '../../helpers/fake_sources.dart';

void main() {
  final outages = parseOutages(fixture('edlcare_outages_49.json'));

  test('reads breakdowns and maintenance, a job with all its lines', () {
    final breakdowns = [
      for (final outage in outages)
        if (outage.kind == OutageKind.breakdown) outage,
    ];
    final jobs = [
      for (final outage in outages)
        if (outage.kind == OutageKind.maintenance) outage,
    ];

    expect(breakdowns, hasLength(12));
    expect(breakdowns.first.customers, 3);
    expect(breakdowns.first.time, DateTime(2026, 10, 20, 9, 24));
    // Three jobs on the same lines until 17:00 are one cut.
    expect(jobs, hasLength(1));
    expect(jobs.single.reason, 'Maintenance, Way Leaves');
    expect(jobs.single.customers, 5513);
    expect(jobs.single.time, DateTime(2026, 10, 20, 17));
    // Each line keeps its own outline.
    expect(
      [for (final shape in jobs.single.shapes) shape.length],
      [248, 24, 72],
    );
  });

  test('a cut covers the places on its lines, not those around them', () {
    // 51 m from the line one breakdown traces; 794 m from the maintenance
    // area and 943 m from another breakdown.
    final cuts = outagesAt(outages, gampahaHome);

    expect(cuts.single.kind, OutageKind.breakdown);
    expect(cuts.single.time, DateTime(2026, 10, 20, 9, 24));
  });

  test('a cut covers the places inside its area', () {
    final cuts = outagesAt(outages, (lat: 7.1, lon: 79.99));

    expect(cuts.single.kind, OutageKind.maintenance);
  });

  test("a cut of one customer covers only a pin on that customer's house", () {
    final spot = outages.firstWhere(
      (outage) => outage.time == DateTime(2026, 10, 20, 9, 36),
    );

    expect(spot.shapes.single, hasLength(1));
    // About 40 m and 80 m north of it.
    expect(spot.covers((lat: 7.03881, lon: 79.96877)), isTrue);
    expect(spot.covers((lat: 7.03917, lon: 79.96877)), isFalse);
  });

  group('the cuts around a place', () {
    /// A point this many kilometres north and east of home.
    GeoPoint from(double north, double east) => (
      lat: gampahaHome.lat + north / 111.195,
      lon: gampahaHome.lon + east / 110.344,
    );
    Outage breakdown(List<GeoPoint> shape) => Outage(
      kind: OutageKind.breakdown,
      customers: 1,
      shapes: [shape],
      time: DateTime(2026, 10, 20, 9),
    );

    test('come nearest first, up to 10 km, without those that cover it', () {
      final around = cutsAround([
        breakdown([from(0, 11)]),
        breakdown([from(-6, 0)]),
        breakdown([from(0, 0)]),
        breakdown([from(0, 3)]),
        breakdown([from(3, -3)]),
      ], gampahaHome);

      expect(
        [for (final near in around) near.km.toStringAsFixed(1)],
        ['3.0', '4.2', '6.0'],
      );
      // East, north-west and south, as parts of a turn from north.
      expect(
        [for (final near in around) near.turn.toStringAsFixed(3)],
        ['0.250', '0.875', '0.500'],
      );
      expect(around.first.cut.shapes, isEmpty);
    });

    test('are where the middle of their nearest line is', () {
      final near = cutsAround([
        Outage(
          kind: OutageKind.maintenance,
          customers: 200,
          shapes: [
            [from(8, 0), from(9, 0)],
            [from(1, 1), from(1, 3)],
          ],
        ),
      ], gampahaHome).single;

      expect(near.km, closeTo(math.sqrt(1 + 4), 0.01));
      expect(near.turn, closeTo(math.atan2(2, 1) / (2 * math.pi), 0.001));
    });

    test('are the same from an answer thinned to its middles, with one '
        'listed by two areas kept once', () {
      final answer = fixture('edlcare_outages_49.json');
      final entries = jsonDecode(answer) as List<Object?>;
      final thinned = thinnedOutages(entries);
      final point = from(1.5, 2);

      expect(jsonEncode(thinned).length, lessThan(answer.length / 5));
      final whole = cutsAround(outagesFrom(entries), point);
      expect(whole, hasLength(greaterThan(5)));
      final around = cutsAround([
        ...outagesFrom(thinned),
        ...outagesFrom(thinned),
      ], point);
      expect(
        [for (final near in around) near.km.toStringAsFixed(3)],
        [for (final near in whole) near.km.toStringAsFixed(3)],
      );
      expect(
        [for (final near in around) near.cut.customers],
        [for (final near in whole) near.cut.customers],
      );
    });
  });

  test('the power is back when the last cut ends, if each has an end', () {
    Outage work(DateTime? end) => Outage(
      kind: OutageKind.maintenance,
      customers: 1,
      shapes: const [],
      time: end,
    );
    final noon = DateTime(2026, 10, 20, 12);
    final five = DateTime(2026, 10, 20, 17);
    DateTime? until(List<Outage> outages) =>
        PlaceCuts(place: home, outages: outages).until;

    expect(until([work(five), work(noon)]), five);
    expect(until([work(five), work(null)]), isNull);
    expect(until([work(five), outages.first]), isNull);
    expect(until(const []), isNull);
  });

  test('provinces and areas are read with their names trimmed', () {
    final provinces = parseRegions(
      fixture('edlcare_provinces.json'),
      'province',
    );
    final areas = parseRegions(fixture('edlcare_areas_wpn.json'), 'area');

    expect(provinces, hasLength(15));
    expect(
      provinces.first,
      const CebRegion(id: 'CP', name: 'Central Province 1'),
    );
    expect(areas, contains(gampaha));
  });

  group('the load shedding schedule', () {
    final cuts = parseSchedule(fixture('edlcare_load_shedding.json'));

    test("is every group's slots, soonest first", () {
      expect([for (final cut in cuts) cut.group], ['A', 'V', 'V', 'W']);
      expect({for (final cut in cuts) cut.name}, {'Load shedding'});
      expect(cuts[1].start, DateTime(2026, 10, 20, 19, 30));
      expect(cuts[1].end, DateTime(2026, 10, 20, 20, 30));
    });

    test('a slot is on from its start to its end', () {
      final shedding = cuts[1];

      expect(shedding.onAt(DateTime(2026, 10, 20, 19, 29)), isFalse);
      expect(shedding.onAt(DateTime(2026, 10, 20, 19, 30)), isTrue);
      expect(shedding.onAt(DateTime(2026, 10, 20, 20, 30)), isFalse);
    });

    test('as a cut on now, it is on until it ends', () {
      final outage = cuts[1].asOutage;

      expect(outage.kind, OutageKind.maintenance);
      expect(outage.reason, 'Load shedding');
      expect(outage.from, DateTime(2026, 10, 20, 19, 30));
      expect(outage.time, DateTime(2026, 10, 20, 20, 30));
    });

    test('the cuts to come at every place come soonest first', () {
      const work = Place(id: 'work', name: 'Work');
      final power = PowerNow(
        places: [
          PlaceCuts(place: home, ahead: [cuts[3]]),
          PlaceCuts(place: work, ahead: [cuts[1], cuts[2]]),
        ],
      );

      expect(
        [for (final (place, _) in cutsAhead(power)) place.name],
        ['Work', 'Work', 'Home'],
      );
      expect(cutsAhead(power, before: DateTime(2026, 10, 21)), [
        (work, cuts[1]),
      ]);
    });
  });

  test("a place is in a group when it is inside one of the group's areas", () {
    final outlines = parseGroupOutlines(fixture('edlcare_group_v.json'));

    expect(outlines.single, hasLength(5));
    expect(inGroup(outlines, gampahaHome), isTrue);
    expect(inGroup(outlines, (lat: 7.2, lon: 79.84)), isFalse);
    expect(inGroup(parseGroupOutlines('[]'), gampahaHome), isFalse);
  });

  group('PowerSetup', () {
    const work = Place(id: 'work', name: 'Work', area: gampaha);

    test('keeps its places as JSON', () {
      const setup = PowerSetup(places: [home, work]);

      expect(PowerSetup.fromJson(setup.toJson()), setup);
      expect(setup.ready, [home]);
      expect(setup.areaIds, {'49'});
    });

    test('reads the first build, which kept one home', () {
      final setup = PowerSetup.fromJson(
        jsonEncode({
          'province': {'id': 'WPN', 'name': 'Western Province North'},
          'area': {'id': '49', 'name': 'Gampaha'},
          'home': {'lat': gampahaHome.lat, 'lon': gampahaHome.lon},
        }),
      );

      expect(setup.places, [home]);
    });

    test('changes, adds and removes a place by its ID', () {
      const setup = PowerSetup(places: [home]);

      final renamed = setup.withPlace(home.copyWith(name: 'House'));
      expect(renamed.places.single.name, 'House');
      expect(setup.withPlace(work).places, [home, work]);
      expect(setup.withPlace(work).without('home').places, [work]);
      expect(PowerSetup.fromJson(null).places, isEmpty);
    });
  });
}
