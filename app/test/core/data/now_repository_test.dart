import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/data/psc_jobs.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';

import '../../helpers/fake_branch.dart';
import '../../helpers/fake_sources.dart';

void main() {
  late AppDatabase database;
  late FakeSources sources;
  late DateTime now;
  late NowRepository phone;

  setUp(() {
    database = memoryDatabase();
    sources = FakeSources();
    now = DateTime(2026, 10, 16, 9);
    phone = sources.repository(database, now: () => now);
  });

  tearDown(() => database.close());

  test('a refresh stores the fuel prices and rates and records each '
      "source's success", () async {
    await phone.refresh();

    final card = await phone.load(const []);
    expect(card.fuel, hasLength(6));
    expect(card.fuel.first.name, 'Petrol 92');
    expect(card.rates.first.rate, 331.286);
    expect(card.ratesFromBackup, isFalse);
    expect(card.fuelAsOf, now);
    final status = await phone.status(NowRepository.ceypetcoSource);
    expect(status.lastSuccess, now);
    expect(status.lastError, isNull);
  });

  test(
    'a failing source is recorded, keeps what it had, and stops nothing',
    () async {
      await phone.refresh();
      final before = now;
      sources.offline = true;
      now = now.add(const Duration(hours: 1));

      await phone.refresh();

      final status = await phone.status(NowRepository.cbslSource);
      expect(status.lastRun, now);
      expect(status.lastSuccess, before);
      expect(status.lastError, contains('offline'));
      expect((await phone.load(const [])).rates, isNotEmpty);
    },
  );

  test('an answer in another shape is a failure like any other', () async {
    sources.ceypetco = '["maintenance"]';

    await phone.refresh();

    final status = await phone.status(NowRepository.ceypetcoSource);
    expect(status.lastSuccess, isNull);
    expect(status.lastError, isNotNull);
    expect((await phone.load(const [])).rates, isNotEmpty);
  });

  test('a price CEYPETCO changes keeps the one before', () async {
    await phone.refresh();
    final json = jsonDecode(sources.ceypetco) as Map<String, Object?>;
    for (final entry in json['data']! as List<Object?>) {
      final row = entry! as Map<String, Object?>;
      if (row['product'] == 'Lanka Petrol 92 Octane') {
        row['price'] = 399;
        row['effectiveDate'] = '2026-10-15T00:00:00.000Z';
      }
    }
    sources.ceypetco = jsonEncode(json);

    await phone.refresh();

    final petrol = (await phone.load(const [])).fuel.first;
    expect(petrol.name, 'Petrol 92');
    expect(petrol.price, 399);
    expect(petrol.since, DateTime(2026, 10, 15));
    expect(petrol.was, 414);
  });

  test('refreshIfStale waits until the last try is old enough', () async {
    const maxAge = Duration(minutes: 15);
    // Read once, the PSC's list waits its own six hours, and CEYPETCO's
    // past prices a day.
    sources
      ..psc = fixture('psc_announcements.html')
      ..ceypetcoPast = fixture('ceypetco_past_prices.json');

    await phone.refreshIfStale(maxAge);
    sources.requests.clear();
    now = now.add(const Duration(minutes: 10));
    await phone.refreshIfStale(maxAge);
    expect(sources.requests, isEmpty);

    now = now.add(const Duration(minutes: 10));
    await phone.refreshIfStale(maxAge);
    expect(sources.requests, ['api.ceypetco.gov.lk', 'www.cbsl.gov.lk']);
  });

  group("CEYPETCO's past prices", () {
    List<double> petrol(NowData card) => [
      for (final point in card.fuelHistories['Petrol 92']!) point.value,
    ];

    setUp(() => sources.ceypetcoPast = fixture('ceypetco_past_prices.json'));

    test('fill in the changes since last January', () async {
      sources.ceypetcoPast = null;
      await phone.refresh();
      expect(petrol(await phone.load(const [])), [414]);

      sources.ceypetcoPast = fixture('ceypetco_past_prices.json');
      now = now.add(const Duration(hours: 6));
      await phone.refresh();

      final card = await phone.load(const []);
      final history = card.fuelHistories['Petrol 92']!;
      expect(history.first.day.isBefore(DateTime(2025, 2)), isTrue);
      expect(history.length, greaterThan(8));
      expect(history.last, PricePoint(DateTime(2026, 9, 30), 414));
      expect(card.fuel.first.was, 399);
    });

    test('are read once a day, and when they fail the prices of today still '
        'count', () async {
      await phone.refresh();
      final past = sources.requests.where((host) => host.contains('ceypetco'));
      expect(past, hasLength(2));

      sources.requests.clear();
      now = now.add(const Duration(hours: 6));
      await phone.refresh();
      expect(past, hasLength(1));

      sources
        ..requests.clear()
        ..ceypetcoPast = '<html>Down</html>';
      now = now.add(const Duration(days: 1));
      await phone.refresh();
      expect(past, hasLength(2));
      final status = await phone.status(NowRepository.ceypetcoSource);
      expect(status.lastSuccess, now);
      expect(
        petrol(await phone.load(const [])).length,
        greaterThan(8),
        reason: 'the copy read before stays',
      );

      // Not asked for on every refresh while they fail.
      sources.requests.clear();
      now = now.add(const Duration(hours: 1));
      await phone.refresh();
      expect(past, hasLength(1));

      sources.requests.clear();
      now = now.add(const Duration(hours: 5));
      await phone.refresh();
      expect(past, hasLength(2));
    });
  });

  group('market prices', () {
    final monday = DateTime(2026, 10, 19);

    setUp(() {
      sources
        ..marketListing = fixture('cbsl_price_report_listing.html')
        ..reports['price_report_20261019_e.pdf'] = fixtureBytes(
          'cbsl_price_report_20261019.pdf',
        );
      now = DateTime(2026, 10, 19, 15);
    });

    test('a refresh reads the reports the listing has, newest first', () async {
      await phone.refresh();

      expect(sources.marketRequests.take(3), [
        'price-report',
        'price_report_20261019_e.pdf',
        'price_report_20261016_e.pdf',
      ]);
      final prices = await phone.marketPrices();
      expect(prices.days, [monday]);
      final beans = prices.goods.firstWhere((good) => good.name == 'Beans');
      expect(beans.quoteOn(monday, market: 'Narahenpita')!.price, 700);
      // The other listed days have no report here: not asked for again.
      expect(prices.skipped, hasLength(11));
      final status = await phone.status(NowRepository.marketSource);
      expect(status.lastSuccess, now);
      expect((await phone.load(const [])).market.quotes(), hasLength(39));
    });

    test("once the day's report is in, the listing isn't looked at", () async {
      await phone.refresh();
      sources.marketRequests.clear();

      now = now.add(const Duration(hours: 3));
      await phone.refresh();
      expect(sources.marketRequests, isEmpty);
    });

    test('until it is, the listing is looked at every two hours', () async {
      now = DateTime(2026, 10, 20, 9);
      await phone.refresh();
      sources.marketRequests.clear();

      now = now.add(const Duration(hours: 1));
      await phone.refresh();
      expect(sources.marketRequests, isEmpty);

      now = now.add(const Duration(hours: 1));
      await phone.refresh();
      expect(sources.marketRequests, ['price-report']);
    });

    test('a report that is not a readable PDF is skipped', () async {
      sources.reports['price_report_20261019_e.pdf'] = utf8.encode(
        '<html>Moved</html>',
      );

      await phone.refresh();

      final prices = await phone.marketPrices();
      expect(prices.days, isEmpty);
      expect(prices.skipped, contains(monday));
      final status = await phone.status(NowRepository.marketSource);
      expect(status.lastError, isNull);
    });

    test('Sources lists them with the other phone sources', () async {
      await phone.refresh();

      final health = await phone.health();
      expect(
        [for (final source in health.phone) source.name],
        [
          'Fuel prices',
          'US dollar',
          'Market prices',
          'Wholesale prices',
          'Jobs (PSC)',
        ],
      );
    });
  });

  group('PSC jobs', () {
    setUp(() => sources.psc = fixture('psc_calls.html'));

    test('a refresh keeps the calls for applications for the feed', () async {
      await phone.refresh();

      final kept = await database.file(pscCallsPath);
      expect(jsonDecode(kept!.body!), parsePscCalls(sources.psc));
      final status = await phone.status(NowRepository.pscSource);
      expect(status.lastSuccess, now);
    });

    test('the list is read again six hours after a read that worked, '
        'and on the next refresh after one that failed', () async {
      sources.offline = true;
      await phone.refresh();
      sources.offline = false;
      now = now.add(const Duration(minutes: 20));
      await phone.refresh();
      expect(sources.requests, contains('psc.gov.lk'));

      sources.requests.clear();
      now = now.add(const Duration(hours: 5));
      await phone.refresh();
      expect(sources.requests, isNot(contains('psc.gov.lk')));

      now = now.add(const Duration(hours: 1));
      await phone.refresh();
      expect(sources.requests, contains('psc.gov.lk'));
    });
  });

  test("abroad, where none of the phone's sources answer, nothing needs a "
      'look until one that worked here stops', () async {
    sources.offline = true;
    await phone.refresh();

    var health = await phone.health();
    expect(health.phone.every((source) => source.notReached), isTrue);
    expect(health.needsALook(now), isFalse);

    sources.offline = false;
    await phone.refresh();
    sources.offline = true;
    now = now.add(const Duration(days: 2));
    await phone.refresh();

    health = await phone.health();
    expect(health.needsALook(now), isTrue);
  });

  group('wholesale prices', () {
    final tuesday = DateTime(2026, 10, 20);
    const weekday = 'Vegetable Pricenew ex1(2026.10.20).pdf';

    setUp(() {
      sources
        ..hartiListing = fixture('harti_listing.html')
        ..bulletins[weekday] = fixtureBytes('harti_2026-10-20.pdf');
      now = DateTime(2026, 10, 20, 15);
    });

    test('the first read takes only the newest bulletin', () async {
      await phone.refresh();

      expect(sources.bulletinRequests, [weekday]);
      final prices = await phone.wholesalePrices();
      expect(prices.days, [tuesday]);
      final beans = prices.quotes('Vegetables', centre: 'Dambulla');
      expect(beans.first.good.name, 'Beans');
      expect(beans.first.now, RangePoint(tuesday, 350, 450));
      expect(prices.quotes('Rice', centre: 'Dambulla'), hasLength(8));
      final status = await phone.status(NowRepository.wholesaleSource);
      expect(status.lastSuccess, now);
      expect((await phone.load(const [])).wholesale, prices);
    });

    test(
      "once the day's bulletin is in, the listing isn't looked at",
      () async {
        await phone.refresh();
        sources.requests.clear();

        now = now.add(const Duration(hours: 3));
        await phone.refresh();
        expect(sources.requests, isNot(contains('www.harti.gov.lk')));
      },
    );

    test('a later read takes the days since the newest it has', () async {
      await phone.refresh();
      String link(String day) =>
          '<a href="assets/pdf/food_price/daily/eng/2026/October/'
          'Vegetable Pricenew ex1($day).pdf">';
      sources
        ..hartiListing = [
          link('2026.10.22'),
          link('2026.10.21'),
          link('2026.10.20'),
        ].join()
        ..bulletins['Vegetable Pricenew ex1(2026.10.21).pdf'] = fixtureBytes(
          'harti_2026-10-20.pdf',
        )
        ..bulletinRequests.clear();
      now = DateTime(2026, 10, 22, 15);

      await phone.refresh();

      expect(sources.bulletinRequests, [
        'Vegetable Pricenew ex1(2026.10.22).pdf',
        'Vegetable Pricenew ex1(2026.10.21).pdf',
      ]);
      final prices = await phone.wholesalePrices();
      expect(prices.days, [tuesday, DateTime(2026, 10, 21)]);
      // The 22nd's isn't there: not asked for again.
      expect(prices.skipped, [DateTime(2026, 10, 22)]);
    });

    test("a bulletin that couldn't be read is not asked for again", () async {
      sources.bulletins.clear();
      await phone.refresh();
      expect((await phone.wholesalePrices()).skipped, [tuesday]);

      sources.bulletinRequests.clear();
      now = now.add(const Duration(hours: 3));
      await phone.refresh();
      expect(sources.bulletinRequests, isNot(contains(weekday)));
    });
  });

  group('the remote off-switch', () {
    test('a paused source is not called; it shows what it had, paused, and '
        'never goes quiet', () async {
      await phone.refresh();
      sources.switches = '{"paused": ["ceypetco"]}';
      sources.requests.clear();
      now = now.add(const Duration(days: 2));

      await phone.refresh();

      expect(sources.requests, isNot(contains('api.ceypetco.gov.lk')));
      expect(sources.requests, contains('www.cbsl.gov.lk'));
      final card = await phone.load(const []);
      expect(card.fuel, hasLength(6));
      final fuel = (await phone.health()).phone.first;
      expect(fuel.name, 'Fuel prices');
      expect(fuel.paused, isTrue);
      expect(fuel.isStale(now), isFalse);
    });

    test('is read before the sources; when the site is out of reach the last '
        'copy stands, and when it has none nothing is paused', () async {
      // The price report shares CBSL's host, so the rates' own status tells.
      Future<DateTime?> ratesRun() async =>
          (await phone.status(NowRepository.cbslSource)).lastRun;
      sources.switches = '{"paused": ["cbsl"]}';
      await phone.refresh();
      expect(await ratesRun(), isNull);

      sources.siteDown = true;
      now = now.add(const Duration(hours: 1));
      await phone.refresh();
      expect(await ratesRun(), isNull);

      sources
        ..siteDown = false
        ..switches = null;
      now = now.add(const Duration(hours: 1));
      await phone.refresh();
      expect(await ratesRun(), now);
      expect(await phone.paused(), isEmpty);
    });

    test('paused, EDLCare is not asked for cuts or groups, and the power '
        'cuts say so', () async {
      await storePowerSetup(phone);
      sources.switches = '{"paused": ["edlcare"]}';

      await phone.refresh();
      await phone.refreshGroups();

      expect(sources.edlPaths, isEmpty);
      expect(sources.groupQueries, isEmpty);
      expect(await phone.groupsDue(), isFalse);
      expect((await phone.powerNow())?.paused, isTrue);
    });
  });

  group('power cuts', () {
    test('without a place, EDLCare is not asked and nothing shows', () async {
      await phone.refresh();

      expect(sources.requests, isNot(contains('edlcare.edl.lk')));
      expect(await phone.powerNow(), isNull);
      final health = await phone.health();
      expect([
        for (final source in health.phone) source.name,
      ], isNot(contains('Power cuts')));
    });

    test("a refresh reads the place's area and finds the cuts at it", () async {
      await storePowerSetup(phone);

      await phone.refresh();

      final power = (await phone.powerNow())!;
      expect(power.places.single.place.name, 'Home');
      expect(power.places.single.outages, hasLength(1));
      expect(power.cut, hasLength(1));
      expect(power.checked, now);
      expect((await phone.load(const [])).power, power);
      final health = await phone.health();
      expect(health.phone.last.name, 'Power cuts');
    });

    test('each area is read once, for however many places are in it', () async {
      await phone.savePowerSetup(
        PowerSetup(
          places: [
            home,
            const Place(
              id: 'work',
              name: 'Work',
              area: gampaha,
              point: (lat: 7.1, lon: 80.0),
            ),
            const Place(
              id: 'school',
              name: 'School',
              area: CebRegion(id: '37', name: 'Negombo'),
              point: (lat: 7.2, lon: 79.84),
            ),
          ],
        ),
      );

      await phone.refreshPower();

      expect(
        sources.edlPaths.where((path) => path.endsWith('/outage-locations')),
        hasLength(2),
      );
    });

    test('looks wanted at the same time are one', () async {
      await storePowerSetup(phone);

      await Future.wait([phone.refreshPower(), phone.refreshPower()]);
      expect(sources.areaQueries, ['49']);
      expect(sources.scheduleQueries, hasLength(1));

      await phone.refreshPower();
      expect(sources.areaQueries, ['49', '49']);
    });

    group('load shedding', () {
      setUp(() async {
        now = DateTime(2026, 10, 20, 12);
        await storePowerSetup(phone);
      });

      test('the schedule is read from yesterday to tomorrow', () async {
        await phone.refreshPower();

        expect(sources.scheduleQueries.single, {
          'from': '2026-10-19',
          'to': '2026-10-22',
        });
      });

      test('no group is looked up while nothing is scheduled', () async {
        sources.powerSchedule = '[]';
        await phone.refresh();
        expect(await phone.groupsDue(), isFalse);
        expect(sources.groupQueries, isEmpty);

        // The sync that finds a schedule finds the group with it.
        sources.powerSchedule = fixture('edlcare_load_shedding.json');
        await phone.refresh();
        expect((await phone.powerNow())!.places.single.group, 'V');
      });

      test("a place's group is found from its point, once a day", () async {
        await phone.refreshPower();
        expect(await phone.groupsDue(), isTrue);
        await phone.refreshGroups();
        // Four groups at a time until the batch the place's group is in.
        expect(await phone.groupsDue(), isFalse);
        expect(sources.groupQueries, contains('V'));
        expect(sources.groupQueries, hasLength(24));

        sources.groupQueries.clear();
        now = now.add(const Duration(hours: 5));
        await phone.refreshGroups();
        expect(sources.groupQueries, isEmpty);

        // A day on, the group it was in is looked at first.
        now = now.add(const Duration(days: 1));
        expect(await phone.groupsDue(), isTrue);
        await phone.refreshGroups();
        expect(sources.groupQueries, ['V']);
      });

      test(
        "the place's group's cuts to come are listed, soonest first",
        () async {
          await phone.refresh();

          final place = (await phone.powerNow())!.places.single;
          expect(place.group, 'V');
          expect(
            [for (final cut in place.ahead) cut.start],
            [DateTime(2026, 10, 20, 19, 30), DateTime(2026, 10, 21, 16, 30)],
          );
          // The map's breakdown is still the cut on now.
          expect(place.outages.single.kind, OutageKind.breakdown);
        },
      );

      test("load shedding on now is the place's cut", () async {
        await phone.refresh();
        now = DateTime(2026, 10, 20, 19, 45);

        final place = (await phone.powerNow())!.places.single;
        expect(place.outages.single.reason, 'Load shedding');
        expect(place.outages.single.time, DateTime(2026, 10, 20, 20, 30));
        expect(place.ahead.single.start, DateTime(2026, 10, 21, 16, 30));
      });

      test('a schedule that fails keeps the last one, quietly, for as long as '
          'it goes', () async {
        await phone.refresh();
        sources.powerSchedule = 'not the schedule';

        await phone.refreshPower();

        final place = (await phone.powerNow())!.places.single;
        expect(place.ahead, hasLength(2));
        expect(place.gap, isNull);
        expect((await phone.status('edlcare')).lastError, isNull);

        now = DateTime(2026, 10, 22, 8);
        expect(
          (await phone.powerNow())!.places.single.gap,
          SheddingGap.schedule,
        );
      });

      test('nobody knows about it until the schedule was read, or while some '
          "have it and the place's group isn't found", () async {
        Future<SheddingGap?> gap() async =>
            (await phone.powerNow())!.places.single.gap;
        sources.powerSchedule = 'not the schedule';
        await phone.refreshPower();
        expect(await gap(), SheddingGap.schedule);

        sources.powerSchedule = fixture('edlcare_load_shedding.json');
        await phone.refreshPower();
        expect(await gap(), isNull, reason: 'none is on now');
        now = DateTime(2026, 10, 20, 19, 45);
        expect(await gap(), SheddingGap.group);

        await phone.refreshGroups();
        expect(await gap(), isNull);
      });

      test(
        'it has its own start, unless the power was off until then',
        () async {
          Future<OffSince?> since() async =>
              (await phone.powerNow())!.places.single.off;
          sources.powerOutages = '[]';
          await phone.refresh();
          now = DateTime(2026, 10, 20, 19, 45);
          expect(await since(), (
            at: DateTime(2026, 10, 20, 19, 30),
            exact: true,
          ));

          // A breakdown reported in the morning, not repaired yet.
          now = DateTime(2026, 10, 20, 19);
          sources.powerOutages = fixture('edlcare_outages_49.json');
          await phone.refreshPower();
          now = DateTime(2026, 10, 20, 19, 45);
          await phone.refreshPower();
          expect((await since())!.at, DateTime(2026, 10, 20, 9, 24));
        },
      );

      test('a place that moved has no group until it is looked up', () async {
        await phone.refresh();
        await phone.savePowerSetup(
          PowerSetup(
            places: [home.copyWith(point: () => (lat: 7.2, lon: 79.84))],
          ),
        );

        expect((await phone.powerNow())!.places.single.group, isNull);
        sources.groupQueries.clear();
        await phone.refreshGroups();
        // In no group: every group was looked at, and none is kept.
        expect(sources.groupQueries, hasLength(26));
        expect((await phone.powerNow())!.places.single.ahead, isEmpty);
      });
    });

    const negombo = CebRegion(id: '37', name: 'Negombo');
    const school = Place(
      id: 'school',
      name: 'School',
      province: westernNorth,
      area: negombo,
      point: (lat: 7.2, lon: 79.84),
    );

    test('each place has when its own area was last read', () async {
      await phone.savePowerSetup(const PowerSetup(places: [home, school]));
      await phone.refreshPower();
      final before = now;
      now = now.add(const Duration(hours: 1));
      sources.refusedAreas.add('37');

      await phone.refreshPower();

      final places = (await phone.powerNow())!.places;
      expect([for (final place in places) place.checked], [now, before]);
      expect((await phone.status('edlcare')).lastError, 'EDLCare answered 429');
    });

    test('a place whose area was never read has no time', () async {
      await storePowerSetup(phone);
      await phone.refreshPower();
      await phone.savePowerSetup(const PowerSetup(places: [home, school]));

      final places = (await phone.powerNow())!.places;
      expect([for (final place in places) place.checked], [now, null]);
    });

    test('a listing kept by an older version has the time EDLCare last '
        'answered', () async {
      await storePowerSetup(phone);
      await phone.refreshPower();
      final kept =
          jsonDecode((await database.file('phone/power-cuts.json'))!.body!)
              as Map<String, Object?>;
      await database.saveFile(
        FileRow(
          path: 'phone/power-cuts.json',
          body: jsonEncode({'areas': kept['areas']}),
          fetchedAt: now,
        ),
      );

      expect((await phone.powerNow())!.places.single.checked, now);
    });

    group('the log', () {
      setUp(() async {
        now = DateTime(2026, 10, 20, 9, 30);
        sources.powerSchedule = '[]';
        await phone.savePowerSetup(const PowerSetup(places: [home, school]));
        sources.areaOutages['37'] = '[]';
      });

      test('each look at an area notes the cuts at its places', () async {
        await phone.refreshPower();
        now = DateTime(2026, 10, 20, 10, 30);
        sources.powerOutages = '[]';
        await phone.refreshPower();

        final logs = await phone.powerLogs();
        final cut = logs['home']!.cuts.single;
        expect(cut.from, DateTime(2026, 10, 20, 9, 24));
        expect(cut.to, now);
        expect(logs['school']!.cuts, isEmpty);
        expect(logs['school']!.since, DateTime(2026, 10, 20, 9, 30));
      });

      test(
        'an area that did not answer says nothing about its places',
        () async {
          await phone.refreshPower();
          now = DateTime(2026, 10, 20, 10, 30);
          sources
            ..powerOutages = '[]'
            ..refusedAreas.add('49');
          await phone.refreshPower();

          final logs = await phone.powerLogs();
          expect(logs['home']!.cuts.single.to, isNull);
          expect(logs['home']!.looked, DateTime(2026, 10, 20, 9, 30));
          expect(logs['school']!.looked, now);
        },
      );

      test('says since when a place has been without power', () async {
        await phone.refreshPower();

        final places = (await phone.powerNow())!.places;
        expect(places.first.off, (
          at: DateTime(2026, 10, 20, 9, 24),
          exact: true,
        ));
        expect(places.last.off, isNull);
      });

      test('has the load shedding of its group, by the schedule', () async {
        sources
          ..powerOutages = '[]'
          ..powerSchedule = fixture('edlcare_load_shedding.json');
        await phone.refresh();
        expect((await phone.powerLogs())['home']!.cuts, isEmpty);
        // The phone was off while it was on.
        now = DateTime(2026, 10, 21, 9);
        await phone.refresh();

        final cut = (await phone.powerLogs())['home']!.cuts.single;
        expect(cut.from, DateTime(2026, 10, 20, 19, 30));
        expect(cut.to, DateTime(2026, 10, 20, 20, 30));
      });

      test('has none of it that was called off, and what the schedule no '
          'longer goes back to', () async {
        Future<List<DateTime>> begun() async => [
          for (final cut in (await phone.powerLogs())['home']!.cuts) cut.from,
        ];
        sources
          ..powerOutages = '[]'
          ..powerSchedule = fixture('edlcare_load_shedding.json');
        await phone.refresh();
        sources.powerSchedule = '[]';
        now = DateTime(2026, 10, 22, 9);
        await phone.refreshPower();
        // Asked from the 21st on, it has nothing for that day.
        expect(await begun(), [DateTime(2026, 10, 20, 19, 30)]);

        now = DateTime(2026, 10, 25, 9);
        await phone.refreshPower();
        expect(await begun(), [DateTime(2026, 10, 20, 19, 30)]);
      });

      test(
        'is there again with a place that is put back within a day',
        () async {
          await phone.refreshPower();
          Future<void> without() async {
            await phone.savePowerSetup(const PowerSetup(places: [school]));
            now = now.add(const Duration(minutes: 5));
            await phone.refreshPower();
            expect((await phone.powerLogs()).keys, ['school']);
          }

          await without();
          await phone.savePowerSetup(const PowerSetup(places: [home, school]));
          expect((await phone.powerLogs())['home']!.cuts, hasLength(1));

          await without();
          now = now.add(const Duration(days: 1));
          await phone.refreshPower();
          await phone.savePowerSetup(const PowerSetup(places: [home, school]));
          expect((await phone.powerLogs()).keys, ['school']);
        },
      );

      test(
        'is dropped with its place, and started again when it moves',
        () async {
          await phone.refreshPower();
          await phone.savePowerSetup(
            PowerSetup(
              places: [home.copyWith(point: () => (lat: 7.3, lon: 80.1))],
            ),
          );
          expect(await phone.powerLogs(), isEmpty);

          now = now.add(const Duration(minutes: 5));
          await phone.refreshPower();
          final logs = await phone.powerLogs();
          expect(logs.keys, ['home']);
          expect(logs['home']!.since, now);
        },
      );
    });

    group('the cuts around a place', () {
      /// A breakdown of twelve homes 4 km north of home.
      String north() => jsonEncode([
        {
          'outageTypeId': 1,
          'numberOfCustomers': 12,
          'timestamp': '2026-10-16 08:15 AM',
          'points': [
            {'lat': gampahaHome.lat + 4 / 111.195, 'lon': gampahaHome.lon},
          ],
        },
      ]);

      Future<void> look({bool Function()? looking, void Function()? onRead}) =>
          phone.refreshAround(
            home,
            looking: looking ?? () => true,
            onRead: onRead,
          );

      setUp(() async {
        await storePowerSetup(phone);
        sources.powerOutages = '[]';
        await phone.refreshPower();
        sources.areaQueries.clear();
      });

      test("come from its province's other areas, one after another", () async {
        sources.areaOutages['27'] = north();
        expect((await phone.powerAround(home)).whole, isFalse);
        var read = 0;

        await look(onRead: () => read++);

        // Every area of the province but its own.
        expect(sources.areaQueries, ['66', '27', '48', '55', '37', '53']);
        expect(read, 6);
        final around = await phone.powerAround(home);
        expect(around.whole, isTrue);
        expect(around.cuts.single.km, closeTo(4, 0.01));
        expect(around.cuts.single.cut.customers, 12);
      });

      test(
        'are read again after a quarter of an hour, the oldest first',
        () async {
          var read = 0;
          await look(looking: () => read < 2, onRead: () => read++);
          expect(sources.areaQueries, ['66', '27']);

          sources.areaQueries.clear();
          now = now.add(const Duration(minutes: 10));
          await look();
          expect(sources.areaQueries, ['48', '55', '37', '53']);

          sources.areaQueries.clear();
          now = now.add(const Duration(minutes: 5));
          await look();
          expect(sources.areaQueries, ['66', '27']);
          // The list of areas is asked for once.
          expect(
            sources.edlPaths.where((path) => path.endsWith('/areas')),
            hasLength(1),
          );
        },
      );

      test(
        "a refusal stops it for a while, and isn't the place's own",
        () async {
          sources.refusedAreas.add('48');
          await look();
          expect(sources.areaQueries, ['66', '27']);
          expect((await phone.status('edlcare')).lastError, isNull);
          expect((await phone.powerAround(home)).whole, isFalse);

          sources
            ..refusedAreas.clear()
            ..areaQueries.clear();
          now = now.add(const Duration(minutes: 14));
          await look();
          expect(sources.areaQueries, isEmpty);

          now = now.add(const Duration(minutes: 1));
          await look();
          expect(sources.areaQueries, hasLength(6));
        },
      );

      test('are not read while EDLCare is paused', () async {
        sources.switches = '{"paused": ["edlcare"]}';
        await phone.refresh();
        sources.edlPaths.clear();

        await look();

        expect(sources.edlPaths, isEmpty);
      });

      test('are gone once their area was read two hours ago, or their work '
          'should have ended', () async {
        sources.areaOutages['27'] = jsonEncode([
          {
            'outageTypeId': 2,
            'interruptionId': '9',
            'interruptionTypeName': 'Way Leaves',
            'numberOfCustomers': 80,
            'timestamp': '26-10-16 09:45 AM',
            'points': [
              {'lat': gampahaHome.lat + 0.02, 'lon': gampahaHome.lon},
            ],
          },
          ...jsonDecode(north()) as List<Object?>,
        ]);
        await look();
        expect((await phone.powerAround(home)).cuts, hasLength(2));

        now = DateTime(2026, 10, 16, 10);
        expect((await phone.powerAround(home)).cuts, hasLength(1));
        now = DateTime(2026, 10, 16, 11, 5);
        expect((await phone.powerAround(home)).cuts, isEmpty);
        expect((await phone.powerAround(home)).whole, isFalse);
      });
    });

    test("an area nobody's place is in any more is not kept", () async {
      await storePowerSetup(phone);
      await phone.refresh();
      await phone.savePowerSetup(
        PowerSetup(
          places: [
            home.copyWith(
              area: () => const CebRegion(id: '37', name: 'Negombo'),
            ),
          ],
        ),
      );
      sources.offline = true;
      await phone.refreshPower();

      expect((await phone.powerNow())!.places.single.outages, isEmpty);
    });
  });
}
