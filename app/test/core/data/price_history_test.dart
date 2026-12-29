import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/price_history.dart';

FeedItem order(
  String published,
  List<KeyNumber> numbers, {
  String? effective,
  String source = 'gazettes',
}) => FeedItem(
  id: 'gazette-$published',
  source: source,
  topic: 'prices',
  headlineEn: 'An order',
  published: DateTime.parse(published),
  effective: effective == null ? null : DateTime.parse(effective),
  keyNumbers: numbers,
);

KeyNumber price(String label, double value, {double? previous}) =>
    KeyNumber(label: label, value: value, unit: 'LKR', previous: previous);

void main() {
  test("a fuel's history joins the gazettes and what CEYPETCO said", () {
    final items = [
      order('2026-08-31', [price('Lanka Petrol 92 Octane', 399)]),
      order('2026-05-30', [
        price('Lanka Petrol 92 Octane', 434),
      ], effective: '2026-06-01'),
    ];
    final rows = [
      const FuelPriceRow(
        product: 'Lanka Petrol 92 Octane',
        effective: '2026-09-30',
        price: 414,
      ),
      const FuelPriceRow(
        product: 'Lanka Auto Diesel',
        effective: '2026-09-30',
        price: 392,
      ),
    ];

    expect(fuelHistory('Petrol 92', rows, items), [
      PricePoint(DateTime(2026, 6), 434),
      PricePoint(DateTime(2026, 8, 31), 399),
      PricePoint(DateTime(2026, 9, 30), 414),
    ]);
  });

  group('without a record, the price before', () {
    const rows = [
      FuelPriceRow(
        product: 'Lanka Petrol 92 Octane',
        effective: '2026-11-30',
        price: 394,
      ),
    ];
    FeedItem revised(String published, double value, double previous) => order(
      published,
      [price('Lanka Petrol 92 Octane', value, previous: previous)],
    );

    test('is the one the gazette of this price names', () {
      expect(
        fuelHistory('Petrol 92', rows, [
          revised('2026-11-30', 394, 424),
          revised('2026-08-31', 399, 434),
        ]),
        [
          PricePoint(DateTime(2026, 8, 31), 399),
          PricePoint(DateTime(2026, 11, 29), 424),
          PricePoint(DateTime(2026, 11, 30), 394),
        ],
        reason: 'the change from 399 to 424 was not gazetted',
      );
    });

    test('is the last one known, when no gazette set this price', () {
      expect(
        fuelHistory('Petrol 92', rows, [revised('2026-08-31', 399, 434)]),
        [
          PricePoint(DateTime(2026, 8, 31), 399),
          PricePoint(DateTime(2026, 11, 30), 394),
        ],
      );
    });

    test('is not known from the price alone', () {
      expect(fuelHistory('Petrol 92', rows, const []), [
        PricePoint(DateTime(2026, 11, 30), 394),
      ]);
    });
  });

  group("with CEYPETCO's own record", () {
    final archive = [
      PricePoint(DateTime(2026, 8, 31), 399),
      PricePoint(DateTime(2026, 10), 414),
      PricePoint(DateTime(2026, 11, 2), 424),
    ];
    const rows = [
      FuelPriceRow(
        product: 'Lanka Petrol 92 Octane',
        effective: '2026-09-30',
        price: 414,
      ),
      FuelPriceRow(
        product: 'Lanka Petrol 92 Octane',
        effective: '2026-11-30',
        price: 394,
      ),
    ];

    test('a change it has a day off counts once', () {
      expect(fuelHistory('Petrol 92', rows, const [], archive: archive), [
        PricePoint(DateTime(2026, 8, 31), 399),
        PricePoint(DateTime(2026, 9, 30), 414),
        PricePoint(DateTime(2026, 11, 2), 424),
        PricePoint(DateTime(2026, 11, 30), 394),
      ]);
    });

    test('gazettes only add what came after it', () {
      final items = [
        order('2026-12-20', [price('Lanka Petrol 92 Octane', 380)]),
        order('2026-07-30', [price('Lanka Petrol 92 Octane', 434)]),
      ];

      expect(fuelHistory('Petrol 92', const [], items, archive: archive), [
        ...archive,
        PricePoint(DateTime(2026, 12, 20), 380),
      ]);
    });

    test('the price in force starts when the price list says', () {
      final late = [
        ...archive,
        PricePoint(DateTime(2026, 11, 28), 394),
        PricePoint(DateTime(2026, 12, 5), 394),
      ];

      expect(
        fuelHistory('Petrol 92', rows, const [], archive: late).last,
        PricePoint(DateTime(2026, 11, 30), 394),
      );
    });
  });

  test('a price listed anew long after, unchanged, keeps its first day', () {
    final points = fuelHistory(
      'Petrol 92',
      const [
        FuelPriceRow(
          product: 'Lanka Petrol 92 Octane',
          effective: '2026-12-31',
          price: 394,
        ),
      ],
      const [],
      archive: [
        PricePoint(DateTime(2026, 11, 2), 424),
        PricePoint(DateTime(2026, 11, 30), 394),
      ],
    );

    expect(points, [
      PricePoint(DateTime(2026, 11, 2), 424),
      PricePoint(DateTime(2026, 11, 30), 394),
    ]);
  });

  test('changes leave out the days that repeat the price before', () {
    expect(
      changes([
        PricePoint(DateTime(2026, 10, 6), 4365),
        PricePoint(DateTime(2026, 11, 5), 4365),
        PricePoint(DateTime(2026, 12, 5), 4200),
      ]),
      [
        PricePoint(DateTime(2026, 10, 6), 4365),
        PricePoint(DateTime(2026, 12, 5), 4200),
      ],
    );
  });

  group('a week before the latest price', () {
    PricePoint day(int day, double value) =>
        PricePoint(DateTime(2026, 12, day), value);

    test('is the last day known a week or more back', () {
      expect(weekBefore([day(10, 1), day(15, 2), day(16, 3), day(22, 4)]), (
        point: day(15, 2),
        week: true,
      ));
      // Friday's report stands in for a missing Monday.
      expect(weekBefore([day(11, 1), day(21, 2)]), (
        point: day(11, 1),
        week: true,
      ));
    });

    test('says when what it has is not a week back', () {
      expect(weekBefore([day(18, 1), day(22, 2)]), (
        point: day(18, 1),
        week: false,
      ));
      expect(weekBefore([day(1, 1), day(22, 2)]), (
        point: day(1, 1),
        week: false,
      ));
      expect(weekBefore([day(22, 2)]), isNull);
    });
  });

  test(
    "the rate joins the workflow's copy and the phone's, the phone's first",
    () {
      const dataset =
          '{"rates": [{"date": "2026-10-01", "rate": 330.7}, '
          '{"date": "2026-10-02", "rate": 330.9}]}';
      final phone = [
        const RateRow(day: '2026-10-02', rate: 331),
        const RateRow(day: '2026-10-05', rate: 331.2),
      ];

      expect(rateHistory(dataset, phone), [
        PricePoint(DateTime(2026, 10), 330.7),
        PricePoint(DateTime(2026, 10, 2), 331),
        PricePoint(DateTime(2026, 10, 5), 331.2),
      ]);
    },
  );

  test('goods keep their prices across orders, without fuel or gas', () {
    final items = [
      order('2026-09-04', [
        price('Tuna 155g', 220),
        price('Lanka Auto Diesel', 1),
      ]),
      order('2026-03-10', [price('Tuna 155g', 240)]),
      order('2026-10-06', [price('Litro 12.5kg', 3690)], source: 'gas'),
    ];

    expect(goodsHistory(items), {
      'Tuna 155g': [
        PricePoint(DateTime(2026, 3, 10), 240),
        PricePoint(DateTime(2026, 9, 4), 220),
      ],
    });
  });

  test('a range starts with the price in force at its start', () {
    final points = [
      PricePoint(DateTime(2026, 6), 434),
      PricePoint(DateTime(2026, 8, 31), 399),
      PricePoint(DateTime(2026, 9, 30), 414),
    ];

    expect(since(points, DateTime(2026, 9)), [
      PricePoint(DateTime(2026, 9), 399),
      PricePoint(DateTime(2026, 9, 30), 414),
    ]);
    expect(since(points, DateTime(2026, 8, 31)), points.skip(1).toList());
    expect(since(points, DateTime(2026, 1)), points);
  });
}
