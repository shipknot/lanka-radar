import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/market_report.dart';
import 'package:lanka_radar/core/data/price_history.dart';

import '../../helpers/fake_sources.dart';

void main() {
  final prices = MarketPrices.fromJson(marketDataset);
  final latest = DateTime(2026, 10, 19);

  MarketGood good(String name, [MarketPrices? from]) =>
      (from ?? prices).goods.firstWhere((good) => good.name == name);

  test("reads the report's days and each market's prices", () {
    expect(prices.days, [DateTime(2026, 10, 16), latest]);
    expect(prices.latest, latest);
    final beans = good('Beans');
    expect(beans.section, 'Vegetables');
    expect(beans.prices['Narahenpita'], [
      PricePoint(DateTime(2026, 10, 16), 650),
      PricePoint(latest, 700),
    ]);
    expect(good('Red Onion (Imp)').prices['Narahenpita'], isEmpty);
    expect(good('Balaya').prices['Negombo'], hasLength(1));
  });

  test('quotes the market picked, or the first other one with a price', () {
    MarketQuote quote(String name, String market) => prices
        .quotes(market: market)
        .firstWhere((quote) => quote.good.name == name);

    expect(quote('Beans', 'Narahenpita').market, 'Narahenpita');
    expect(quote('Beans', 'Narahenpita').price, 700);
    expect(quote('Beans', 'Narahenpita').points, hasLength(2));
    expect(quote('Beans', defaultFoodMarket).market, 'Pettah');
    expect(quote('Red Onion (Imp)', 'Narahenpita').market, 'Pettah');
    expect(quote('Thalapath', 'Dambulla').market, 'Negombo');
  });

  test('leaves out goods the latest report has no price for', () {
    expect(
      [for (final quote in prices.quotes()) quote.good.name],
      ['Beans', 'Red Onion (Imp)', 'Egg (White)', 'Thalapath', 'Samba'],
    );
  });

  test('says what a price is for', () {
    expect(good('Beans').aUnit, 'a kilo');
    expect(good('Egg (White)').aUnit, 'each');
    expect(
      const MarketGood(name: 'Coconut oil', unit: 'l', section: 'Other').aUnit,
      'a litre',
    );
  });

  test('is empty before the workflow has written it', () {
    expect(MarketPrices.fromJson(null).quotes(), isEmpty);
    expect(MarketPrices.fromJson(null).latest, isNull);
  });

  test('a report adds its day, and the JSON reads back the same', () {
    final tuesday = DateTime(2026, 10, 20);
    final next = prices
        .withReport(tuesday, const [
          ReportRow(
            name: 'Beans',
            unit: 'kg',
            section: 'Vegetables',
            retail: {'Narahenpita': 720, 'Pettah': null},
          ),
          ReportRow(
            name: 'Carrot',
            unit: 'kg',
            section: 'Vegetables',
            retail: {'Pettah': 230},
          ),
        ])
        .skipping(DateTime(2026, 10, 21));

    expect(next.latest, tuesday);
    // Pettah had no beans that day: Narahenpita did.
    final beans = good('Beans', next).quoteOn(tuesday)!;
    expect((beans.market, beans.price), ('Narahenpita', 720));
    expect(beans.points, hasLength(3));
    expect(good('Beans', next).prices['Pettah'], hasLength(2));
    expect(good('Carrot', next).prices.keys, ['Pettah']);
    expect(MarketPrices.fromJson(jsonEncode(next.toJson())), next);
  });

  test('a report read again replaces its day', () {
    final again = prices.withReport(latest, const [
      ReportRow(
        name: 'Beans',
        unit: 'kg',
        section: 'Vegetables',
        retail: {'Narahenpita': 710},
      ),
    ]);

    expect(again.days, prices.days);
    expect(good('Beans', again).prices['Narahenpita']!.last.value, 710);
  });
}
