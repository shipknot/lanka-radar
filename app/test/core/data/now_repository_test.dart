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
    // Read once, the PSC's homepage waits its own six hours, and CEYPETCO's
    // past prices a day.
    sources
      ..psc = fixture('psc_home.html')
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
          'USD/LKR',
          'Market prices',
          'Wholesale prices',
          'Jobs (PSC)',
        ],
      );
    });
  });

  group('PSC jobs', () {
    setUp(() => sources.psc = fixture('psc_home.html'));

    test('a refresh keeps the announcements for the feed', () async {
      await phone.refresh();

      final kept = await database.file(pscAnnouncementsPath);
      expect(jsonDecode(kept!.body!) as List<Object?>, hasLength(7));
      final status = await phone.status(NowRepository.pscSource);
      expect(status.lastSuccess, now);
    });

    test('the homepage is read again six hours after a read that worked, '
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

    group('load shedding', () {
      setUp(() async {
        now = DateTime(2026, 10, 20, 12);
        await storePowerSetup(phone);
      });

      test('the schedule is read for today and tomorrow', () async {
        await phone.refreshPower();

        expect(sources.scheduleQueries.single, {
          'from': '2026-10-20',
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

      test('a schedule that fails keeps the last one, quietly', () async {
        await phone.refresh();
        sources.powerSchedule = 'not the schedule';

        await phone.refreshPower();

        expect((await phone.powerNow())!.places.single.ahead, hasLength(2));
        expect((await phone.status('edlcare')).lastError, isNull);
      });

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
