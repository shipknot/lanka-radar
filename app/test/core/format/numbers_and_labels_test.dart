import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/labels.dart';
import 'package:lanka_radar/core/format/numbers.dart';

void main() {
  test('amounts: whole numbers grouped, others with two decimals', () {
    expect(amount(399), '399');
    expect(amount(2150), '2,150');
    expect(amount(1250000), '1,250,000');
    expect(amount(336.3944), '336.39');
    expect(amount(4748.84), '4,748.84');
    expect(amount(-1250.5), '-1,250.50');
  });

  test('file sizes: whole KB, then MB with one decimal', () {
    expect(fileSize(300), '1 KB');
    expect(fileSize(702464), '686 KB');
    expect(fileSize(13002342), '12.4 MB');
  });

  test('fuel names shorten to their common names', () {
    expect(shortLabel('Lanka Petrol 92 Octane'), 'Petrol 92');
    expect(shortLabel('Lanka Petrol 95 Octane Euro 4'), 'Petrol 95');
    // Only 95 is sold as Euro 4: a gazette that says 92 means it.
    expect(shortLabel('Lanka Petrol 92 Octane Euro 4'), 'Petrol 95');
    expect(shortLabel('Lanka Auto Diesel'), 'Diesel');
    expect(shortLabel('Lanka Super Diesel 4 Star Euro 4'), 'Super diesel');
    expect(shortLabel('Lanka Kerosene'), 'Kerosene');
    expect(shortLabel('Lanka Industrial Kerosene'), 'Industrial kerosene');
    expect(shortLabel('Tuna 155g'), 'Tuna 155g');
  });

  test('foods read as people say them', () {
    expect(foodName('Big Onion (Imp)'), 'Big onion, imported');
    expect(foodName('Kekulu (White)'), 'White kekulu');
    expect(foodName('Beans'), 'Beans');
  });

  test("a price order's goods read as on a shelf", () {
    expect(orderedGood('Tuna 155g'), (name: 'Tuna, 155 g', upTo: null));
    expect(orderedGood('Jack Mackerel 425 g'), (
      name: 'Jack Mackerel, 425 g',
      upTo: null,
    ));
    expect(orderedGood('1 litre - 1.499 litre'), (
      name: '1 litre',
      upTo: 'up to 1.499 litres',
    ));
    expect(orderedGood('350ml-499 ml'), (name: '350 ml', upTo: 'up to 499 ml'));
    expect(orderedGood('White sugar'), (name: 'White sugar', upTo: null));
  });

  test('card dates leave out the current year', () {
    final today = DateTime(2026, 10, 16);

    expect(cardDate(DateTime(2026, 10, 12), today: today), '12 Oct');
    expect(cardDate(DateTime(2025, 12, 31), today: today), '31 Dec 2025');
    expect(monthHeading(DateTime(2026, 9, 8)), 'September 2026');
  });

  test('longer dates for headings and lists of days', () {
    final today = DateTime(2026, 12, 28);

    expect(longDate(DateTime(2026, 12, 24), today: today), '24 December');
    expect(longDate(DateTime(2025, 12, 24), today: today), '24 December 2025');
    expect(monthName(DateTime(2026, 10, 6), today: today), 'October');
    expect(monthName(DateTime(2025, 10, 6), today: today), 'October 2025');
    expect(dayName(DateTime(2026, 12, 24)), 'Thursday 24 Dec');
  });
}
