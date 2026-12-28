import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';

import '../../helpers/fake_sources.dart';

void main() {
  test('CEYPETCO: the six active fuel prices, fuel oils left out', () {
    final prices = parseFuelPrices(fixture('ceypetco_fuel_prices.json'));

    expect(
      [for (final price in prices) price.product],
      [
        'Lanka Auto Diesel',
        'Lanka Industrial Kerosene',
        'Lanka Kerosene',
        'Lanka Petrol 92 Octane',
        'Lanka Petrol 95 Octane Euro 4',
        'Lanka Super Diesel 4 Star Euro 4',
      ],
    );
    final petrol = prices[3];
    expect(petrol.price, 414);
    expect(petrol.effective, DateTime(2026, 9, 30));
  });

  test('CEYPETCO: an answer without success is an error', () {
    expect(
      () => parseFuelPrices('{"success": false, "data": []}'),
      throwsFormatException,
    );
  });

  test('CEYPETCO: the past prices come from their own address', () async {
    final asked = <http.Request>[];
    final ceypetco = Ceypetco(
      client: MockClient((request) async {
        asked.add(request);
        return http.Response.bytes(
          fixtureBytes('ceypetco_past_prices.json'),
          200,
        );
      }),
    );

    final archive = await ceypetco.pastPrices(from: DateTime(2026));

    expect(archive.prices['Diesel']!.last.value, 397);
    expect(asked.single.url, Ceypetco.pastApi);
    expect(asked.single.headers['User-Agent'], contains('LankaRadar'));
  });

  test("CBSL: each day's rate from the results table", () {
    final rates = parseUsdRates(fixture('cbsl_usd_rates.html'));

    expect(rates, hasLength(12));
    expect(rates[DateTime(2026, 10, 16)], 331.286);
    expect(
      rates.keys.reduce((a, b) => a.isBefore(b) ? a : b),
      DateTime(2026, 10),
    );
  });

  test('CBSL: a page without the table is an error', () {
    expect(
      () => parseUsdRates('<html>Forbidden</html>'),
      throwsFormatException,
    );
  });

  test("PSC: the homepage's announcements, asked for by name", () async {
    final asked = <http.Request>[];
    final psc = Psc(
      client: MockClient((request) async {
        asked.add(request);
        return http.Response.bytes(fixtureBytes('psc_home.html'), 200);
      }),
    );

    expect(await psc.announcements(), hasLength(7));
    expect(asked.single.url.toString(), 'https://psc.gov.lk/index.php?lang=en');
    expect(asked.single.headers['User-Agent'], userAgent);
  });

  test('PSC: an answer other than 200 is an error', () async {
    final psc = Psc(
      client: MockClient((request) async => http.Response('', 403)),
    );

    await expectLater(
      psc.announcements(),
      throwsA(
        isA<SourceException>().having((e) => e.statusCode, 'status', 403),
      ),
    );
  });
}
