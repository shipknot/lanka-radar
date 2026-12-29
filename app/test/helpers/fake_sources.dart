import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lanka_radar/core/data/data_branch.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/market_report.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:pdfrx/pdfrx.dart';

/// A saved response from test/fixtures, byte for byte.
String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// A saved response from test/fixtures as bytes.
List<int> fixtureBytes(String name) =>
    File('test/fixtures/$name').readAsBytesSync();

/// Starts PDFium as the app does. The test run builds it into
/// `build/native_assets/<os>`; Windows finds it on the PATH, but on Linux
/// pdfium_dart looks beside flutter_tester, so it is named.
Future<void> _pdfium() async {
  final built = Directory('build/native_assets');
  if (built.existsSync()) {
    Pdfrx.pdfiumModulePath ??= built
        .listSync(recursive: true)
        .whereType<File>()
        .map((file) => file.path)
        .where(RegExp(r'pdfium\.(so|dll|dylib)$').hasMatch)
        .firstOrNull;
  }
  await pdfrxInitialize(
    tmpPath: Directory.systemTemp.createTempSync('pdfrx').path,
  );
}

/// Reads a price report's characters with PDFium, as the app does.
Future<List<ReportChar>> readReport(Uint8List pdf) async {
  await _pdfium();
  return reportChars(pdf);
}

/// Reads a HARTI bulletin's pages with PDFium, as the app does.
Future<List<List<ReportChar>>> readBulletin(Uint8List pdf) async {
  await _pdfium();
  return bulletinPages(pdf);
}

/// CEYPETCO and CBSL in memory, answering with the responses saved in M1
/// unless told to fail. CBSL's price report listing is empty unless given,
/// and of the reports only the ones in [reports] are there. EDLCare answers
/// with the Western Province North areas and Gampaha's outages (20 Oct 2026),
/// an invented load shedding schedule, and an invented outline for group V
/// around [gampahaHome] (no areas for any other group).
class FakeSources {
  String ceypetco = fixture('ceypetco_fuel_prices.json');

  /// CEYPETCO's past prices (ceypetco_past_prices.json is its answer of 28 Dec
  /// 2026); not there unless given.
  String? ceypetcoPast;
  String cbsl = fixture('cbsl_usd_rates.html');
  String marketListing = '<html></html>';

  /// HARTI's listing (empty unless given) and its bulletins by file name.
  String hartiListing = '<html></html>';
  final bulletins = <String, List<int>>{};

  /// The file names of the bulletins asked for.
  final bulletinRequests = <String>[];

  /// The PSC's list, empty unless given (psc_announcements.html is the one
  /// saved on 28 Dec 2026), so other tests' feeds have no job items from it.
  String psc = '<html></html>';
  String powerOutages = fixture('edlcare_outages_49.json');

  /// What EDLCare lists for an area, by its ID, in place of [powerOutages].
  final areaOutages = <String, String>{};

  /// The areas EDLCare refuses, as it does when asked too much at once.
  final refusedAreas = <String>{};

  /// The area of each outage request, in order.
  final areaQueries = <String>[];
  String powerSchedule = fixture('edlcare_load_shedding.json');

  /// The query of each schedule request.
  final scheduleQueries = <Map<String, String>>[];

  /// The group of each group outline request, in order.
  final groupQueries = <String>[];

  /// The path of each EDLCare request.
  final edlPaths = <String>[];
  final reports = <String, List<int>>{};
  bool offline = false;

  /// Sites that answer only once their future is done, by host.
  final slow = <String, Future<void>>{};

  /// The hosts of the requests to the sources (the data site's not included).
  final requests = <String>[];

  /// The data site's switches.json (missing unless given), and whether the
  /// site is out of reach while the sources answer.
  String? switches;
  bool siteDown = false;

  /// The paths of the requests to CBSL's price reports and their listing.
  final marketRequests = <String>[];

  String _schedule(Map<String, String> query) {
    scheduleQueries.add(query);
    return powerSchedule;
  }

  String _outages(String area) {
    areaQueries.add(area);
    return areaOutages[area] ?? powerOutages;
  }

  String _outlines(String group) {
    groupQueries.add(group);
    return group == 'V' ? fixture('edlcare_group_v.json') : '[]';
  }

  http.Client get client => MockClient((request) async {
    if (offline) {
      throw http.ClientException('offline', request.url);
    }
    if (request.url.host == 'shipknot.github.io') {
      if (siteDown) {
        throw http.ClientException('site down', request.url);
      }
      return switch (switches) {
        final String body when request.url.path.endsWith('/switches.json') =>
          http.Response.bytes(utf8.encode(body), 200),
        _ => http.Response('', 404),
      };
    }
    requests.add(request.url.host);
    await slow[request.url.host];
    final path = request.url.path;
    if (request.url.host == 'edlcare.edl.lk') {
      edlPaths.add(path);
      if (refusedAreas.contains(request.url.queryParameters['areaId'])) {
        return http.Response('', 429);
      }
    }
    if (request.url.host == 'www.cbsl.gov.lk' && path.contains('price')) {
      marketRequests.add(path.split('/').last);
    }
    if (request.url.host == 'www.harti.gov.lk' &&
        path.contains('/food_price/')) {
      final name = Uri.decodeFull(path.split('/').last);
      bulletinRequests.add(name);
      final pdf = bulletins[name];
      return pdf == null
          ? http.Response('', 404)
          : http.Response.bytes(pdf, 200);
    }
    if (path.contains('/pricerpt/')) {
      final pdf = reports[path.split('/').last];
      return pdf == null
          ? http.Response('', 404)
          : http.Response.bytes(pdf, 200);
    }
    final body = switch (request.url.host) {
      'edlcare.edl.lk' when path.endsWith('/provinces') => fixture(
        'edlcare_provinces.json',
      ),
      'edlcare.edl.lk' when path.endsWith('/areas') => fixture(
        'edlcare_areas_wpn.json',
      ),
      'edlcare.edl.lk' when path.endsWith('/outage-locations') => _outages(
        request.url.queryParameters['areaId']!,
      ),
      'edlcare.edl.lk' when path.endsWith('/load-shedding-events') => _schedule(
        request.url.queryParameters,
      ),
      'edlcare.edl.lk' when path.endsWith('/demand-mgmt-clusters') => _outlines(
        request.url.queryParameters['groupId']!,
      ),
      'api.ceypetco.gov.lk' when path.contains('/historical-prices/') =>
        ceypetcoPast,
      'api.ceypetco.gov.lk' => ceypetco,
      'psc.gov.lk' => psc,
      'www.cbsl.gov.lk' when path.endsWith('/price-report') => marketListing,
      'www.harti.gov.lk' when path.endsWith('/daily-price.php') => hartiListing,
      'www.cbsl.gov.lk' => cbsl,
      _ => null,
    };
    return body == null
        ? http.Response('', 404)
        : http.Response.bytes(utf8.encode(body), 200);
  });

  NowRepository repository(AppDatabase database, {DateTime Function()? now}) =>
      NowRepository(
        database: database,
        ceypetco: Ceypetco(client: client),
        cbsl: Cbsl(client: client),
        market: CbslMarket(client: client, read: readReport),
        harti: HartiWholesale(client: client, read: readBulletin),
        psc: Psc(client: client),
        edl: EdlCare(client: client),
        remote: DataBranch(client: client),
        now: now,
        tamilNames: () async => const {'Deepavali': 'TA Deepavali'},
      );
}

/// Market prices from two reports, as the phone keeps them: beans everywhere, imported red onions not at Narahenpita, thalapath only at
/// Negombo, balaya not in the latest report, and samba.
const marketDataset = '''
{
  "days": ["2026-10-16", "2026-10-19"],
  "items": [
    {"name": "Beans", "unit": "kg", "section": "Vegetables",
     "prices": {"Pettah": [600, 600], "Dambulla": [430, 430],
                "Narahenpita": [650, 700]}},
    {"name": "Red Onion (Imp)", "unit": "kg", "section": "Other",
     "prices": {"Pettah": [440, 450], "Narahenpita": [null, null]}},
    {"name": "Egg (White)", "unit": "each", "section": "Other",
     "prices": {"Pettah": [36, 36], "Narahenpita": [37, 37]}},
    {"name": "Thalapath", "unit": "kg", "section": "Fish",
     "prices": {"Negombo": [2100, 2100]}},
    {"name": "Balaya", "unit": "kg", "section": "Fish",
     "prices": {"Negombo": [1500, null]}},
    {"name": "Samba", "unit": "kg", "section": "Rice",
     "prices": {"Pettah": [240, 240], "Narahenpita": [240, 240]}}
  ]
}
''';

/// Stores [marketDataset] as the market prices the phone has read.
Future<void> storeMarketPrices(AppDatabase database) => database.saveFile(
  FileRow(
    path: NowRepository.marketPath,
    body: marketDataset,
    fetchedAt: DateTime(2026, 10, 19, 12),
  ),
);

/// A point in Gampaha 51 m from the line a breakdown traces, 794 m from the
/// area of three maintenance jobs on the same lines and 943 m from another
/// breakdown, in edlcare_outages_49.json: only the first covers it.
const gampahaHome = (lat: 7.0905, lon: 79.9940);

const westernNorth = CebRegion(id: 'WPN', name: 'Western Province North');
const gampaha = CebRegion(id: '49', name: 'Gampaha');

/// Home, in Gampaha at [gampahaHome].
const home = Place(
  id: 'home',
  name: 'Home',
  province: westernNorth,
  area: gampaha,
  point: gampahaHome,
);

/// Stores [home] as the one place watched.
Future<void> storePowerSetup(NowRepository phone) =>
    phone.savePowerSetup(const PowerSetup(places: [home]));
