import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/harti_bulletin.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

import '../../helpers/fake_branch.dart';

/// A price with a line, for tests that only need its [id].
PriceLine priceLine(String id) => PriceLine(
  id: id,
  name: id,
  unit: 'each',
  icon: AppIcons.basket,
  points: [
    PricePoint(DateTime(2026, 12), 1),
    PricePoint(DateTime(2026, 12, 2), 2),
  ],
);

void main() {
  final today = DateTime(2026, 12, 24);

  PriceBook book({
    NowData now = const NowData(),
    List<FeedItem> items = const [],
    String market = defaultFoodMarket,
    String centre = defaultWholesaleCentre,
  }) => PriceBook(
    now: now,
    items: items,
    today: today,
    market: market,
    centre: centre,
  );

  List<PricePoint> days(Map<int, double> values) => [
    for (final MapEntry(key: day, value: price) in values.entries)
      PricePoint(DateTime(2026, 12, day), price),
  ];

  group('how a price moved', () {
    test('one that holds goes by the price before', () {
      final up = PriceMove.held([
        PricePoint(DateTime(2026, 11, 2), 394),
        PricePoint(DateTime(2026, 11, 30), 424),
      ], today: today);
      expect((up.change, up.text), (30, '30 since 30 Nov'));

      final same = PriceMove.held([
        PricePoint(DateTime(2026, 10, 6), 4365),
        PricePoint(DateTime(2026, 12, 5), 4365),
      ], today: today);
      expect((same.change, same.text), (0, 'Same since October'));

      final first = PriceMove.held([
        PricePoint(DateTime(2026, 11, 30), 394),
      ], today: today);
      expect((first.change, first.text), (null, 'since 30 Nov'));
    });

    test('one that moves most days goes by a week before', () {
      PriceMove? move(Map<int, double> values) =>
          PriceMove.weekly(days(values), today: today);

      final up = move({15: 800, 18: 900, 22: 1100})!;
      expect((up.change, up.text), (300, '300 in a week'));
      expect(up.percent, 37.5);

      expect(move({15: 215, 22: 215})!.text, 'Same as a week ago');
      final days4 = move({18: 200, 22: 180})!;
      expect((days4.text, days4.percent), ('20 since 18 Dec', null));
      expect(move({18: 200, 22: 200})!.text, 'Same since 18 Dec');
      expect(move({22: 200}), isNull);
    });
  });

  test('fuel lists every fuel, and the front the two most cars use', () {
    FuelNow fuel(String name, double price) =>
        FuelNow(name: name, price: price, since: DateTime(2026, 11, 30));
    final prices = book(
      now: NowData(
        fuel: [
          fuel('Petrol 92', 394),
          fuel('Petrol 95', 490),
          fuel('Diesel', 397),
          fuel('Kerosene', 285),
        ],
        fuelHistories: {
          for (final (name, price) in [
            ('Petrol 92', 394.0),
            ('Petrol 95', 490.0),
            ('Diesel', 397.0),
            ('Kerosene', 285.0),
          ])
            name: [
              PricePoint(DateTime(2026, 11, 2), price + 30),
              PricePoint(DateTime(2026, 11, 30), price),
            ],
        },
        fuelAsOf: today,
      ),
    );

    expect(prices.fuel, hasLength(4));
    expect(prices.fuel.first.detail, 'since 30 Nov');
    expect(prices.fuel.first.move!.change, -30);
    expect(prices.fuel.last.icon, AppIcons.kerosene);
    expect(
      [for (final line in prices.everyDay) line.name],
      ['Petrol 92', 'Diesel'],
    );
    expect(prices.onGraph(null).first.id, PriceBook.fuelId('Petrol 92'));
    expect(prices.onGraph(PricePage.fuel), prices.fuel);
    expect(prices.fuel.first.latest(5), [
      (PricePoint(DateTime(2026, 11, 30), 394), -30),
      (PricePoint(DateTime(2026, 11, 2), 424), null),
    ]);
  });

  group('food', () {
    MarketGood good(
      String name,
      Map<String, Map<int, double>> prices, {
      String section = 'Vegetables',
      String unit = 'kg',
    }) => MarketGood(
      name: name,
      unit: unit,
      section: section,
      prices: {
        for (final MapEntry(key: place, value: values) in prices.entries)
          place: days(values),
      },
    );
    final now = NowData(
      market: MarketPrices(
        days: [DateTime(2026, 12, 15), DateTime(2026, 12, 22)],
        goods: [
          good('Beans', {
            'Pettah': {15: 800, 22: 1100},
            'Narahenpita': {15: 1000, 22: 1400},
          }),
          good('Carrot', {
            'Pettah': {15: 1000, 22: 800},
          }),
          good('Pumpkin', {
            'Pettah': {15: 180, 22: 180},
          }),
          good('Big Onion (Local)', section: 'Other', {
            'Dambulla': {15: 200, 22: 190},
          }),
          good('Egg (White)', section: 'Other', unit: 'each', {
            'Pettah': {15: 46, 22: 47},
          }),
          good('Balaya', section: 'Fish', {
            'Negombo': {15: 1200, 22: 1200},
          }),
        ],
      ),
    );

    test('groups by kind, saying the unit and the place only where it is '
        'another one', () {
      final food = book(now: now).food;

      expect(
        [for (final group in food) (group.title, group.note)],
        [('Vegetables', null), ('Every day', null), ('Fish', 'at Negombo')],
      );
      final [onion, egg] = food[1].lines;
      expect((onion.name, onion.detail), ('Big onion, local', 'Dambulla'));
      expect((egg.name, egg.detail), ('Egg', 'each'));
      expect(egg.unit, 'each, Pettah');
      expect(food.first.lines.first.detail, isNull);
      expect(food.last.lines.single.detail, isNull);
    });

    test('the front shows what moved most for its price', () {
      final prices = book(now: now);

      expect(
        [for (final line in prices.movers) line.name],
        ['Beans', 'Carrot', 'Big onion, local', 'Egg'],
      );
      expect(prices.onGraph(null), prices.movers);
    });

    test('another market has its own prices, and each can be compared', () {
      final prices = book(now: now, market: 'Narahenpita');
      final beans = prices.food.first.lines.first;

      expect((beans.price, beans.unit), (1400, 'a kilo, Narahenpita'));
      expect(prices.food.first.lines[1].detail, 'Pettah');
      expect(prices.atMarkets(beans), {
        'Pettah': '1,100',
        'Narahenpita': '1,400',
      });
    });
  });

  test("wholesale: the centre's vegetables, the rest at Pettah, as ranges", () {
    const samba = WholesaleRow(
      name: 'Samba 1',
      group: 'Rice',
      unit: 'kg',
      prices: {'Pettah': (low: 225, high: 230)},
    );
    WholesaleRow beans(double low, double high) => WholesaleRow(
      name: 'Beans',
      group: 'Vegetables',
      unit: 'kg',
      prices: {
        'Dambulla': (low: low, high: high),
        'Kandy': (low: low + 50, high: high + 50),
      },
    );
    final prices = book(
      now: NowData(
        wholesale: const WholesalePrices()
            .withBulletin(DateTime(2026, 12, 15), [beans(700, 800), samba])
            .withBulletin(DateTime(2026, 12, 22), [beans(1000, 1100), samba]),
      ),
    );

    final [vegetables, rice] = prices.wholesale;
    expect((vegetables.title, vegetables.note), ('Vegetables', null));
    expect((rice.title, rice.note), ('Rice', 'at Pettah'));
    final line = vegetables.lines.single;
    expect(line.range, rangeText(1000, 1100));
    expect(line.price, 1050);
    expect(line.unit, '1,000 to 1,100 a kilo');
    expect(line.move!.text, '300 in a week');
    expect(prices.atCentres(line), {
      'Dambulla': rangeText(1000, 1100),
      'Kandy': rangeText(1050, 1150),
    });
  });

  test('a wholesale price of a single day has no line yet', () {
    final prices = book(
      now: NowData(
        wholesale: const WholesalePrices().withBulletin(
          DateTime(2026, 12, 22),
          [
            const WholesaleRow(
              name: 'Beans',
              group: 'Vegetables',
              unit: 'kg',
              prices: {'Dambulla': (low: 400, high: 400)},
            ),
          ],
        ),
      ),
    );

    expect(prices.wholesale.single.lines.single.unit, 'a kilo, Dambulla');
    expect(prices.onGraph(PricePage.wholesale), isEmpty);
  });

  test("gas: Litro's usual cylinder on the front, in the district", () {
    final prices = book(
      items: [
        for (final day in ['2026-12-05', '2026-10-06'])
          FeedItem.fromJson(
            gasList(day, {
              'Colombo': [4365, 1750, 815],
            }),
          ),
      ],
    );

    final gas = prices.everyDay.single;
    expect((gas.name, gas.detail), ('Litro gas', '12.5 kg, Colombo'));
    expect(gas.move!.text, 'Same since October');
    expect(prices.litro!.prices, hasLength(3));
  });

  test('legal prices go by the order that set them, the newest first', () {
    FeedItem order(String day, String? goods, Map<String, double> prices) =>
        FeedItem(
          id: 'gazette-$day',
          source: 'gazettes',
          topic: 'prices',
          headlineEn: 'Consumer Affairs Authority Act',
          published: DateTime.parse(day),
          keyNumbers: [
            for (final MapEntry(key: label, value: price) in prices.entries)
              KeyNumber(label: label, value: price, unit: 'LKR'),
          ],
          data: {'goods': ?goods},
        );
    final prices = book(
      items: [
        order('2026-09-04', 'Tinned fish', {'Tuna 155g': 480}),
        order('2026-06-10', null, {'1 litre - 1.499 litre': 100}),
        order('2026-03-10', 'Tinned fish', {'Tuna 155g': 500}),
      ],
    );

    final [fish, water] = prices.legal;
    expect((fish.title, fish.note), ('Tinned fish', 'gazette of 4 September'));
    expect(fish.lines.single.name, 'Tuna, 155 g');
    expect(fish.lines.single.move!.change, -20);
    expect(water.title, 'Price order');
    expect(water.lines.single.detail, 'up to 1.499 litres');
    expect(water.lines.single.move, isNull);
    expect(prices.orders, hasLength(3));
    expect(prices.onGraph(PricePage.legal), isEmpty);
  });
}
