import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/fuel_archive.dart';
import 'package:lanka_radar/core/data/price_history.dart';

import '../../helpers/fake_sources.dart';

void main() {
  final body = fixture('ceypetco_past_prices.json');

  test("reads each fuel's changes, starting with the price in force then", () {
    final archive = FuelArchive.parse(body, from: DateTime(2026));

    expect(archive.prices.keys, [
      'Petrol 95',
      'Petrol 92',
      'Diesel',
      'Super diesel',
      'Kerosene',
      'Industrial kerosene',
    ]);
    final petrol = archive.prices['Petrol 92']!;
    expect(petrol.first.day, DateTime(2026));
    expect(petrol.last, PricePoint(DateTime(2026, 11, 30), 394));
    expect(petrol, contains(PricePoint(DateTime(2026, 11, 2), 424)));
    expect(
      [
        for (var index = 1; index < petrol.length; index++)
          petrol[index].value == petrol[index - 1].value,
      ],
      everyElement(isFalse),
      reason: 'a row where only another fuel changed is no change',
    );
  });

  test('round trips through what the phone keeps', () {
    final archive = FuelArchive.parse(body, from: DateTime(2025));

    expect(FuelArchive.fromJson(jsonEncode(archive.toJson())), archive);
    expect(FuelArchive.fromJson(null).prices, isEmpty);
  });

  test('an answer without rows is an error', () {
    for (final answer in ['{"data": []}', '["maintenance"]', '{}']) {
      expect(
        () => FuelArchive.parse(answer, from: DateTime(2026)),
        throwsFormatException,
      );
    }
  });
}
