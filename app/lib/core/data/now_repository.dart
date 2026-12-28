import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:lanka_radar/core/data/data_branch.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/fuel_archive.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/health.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/psc_jobs.dart';
import 'package:lanka_radar/core/data/switches.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/core/format/dates.dart';

/// How a source the phone reads itself last went.
final class SourceStatus extends Equatable {
  const SourceStatus({this.lastRun, this.lastSuccess, this.lastError});

  factory SourceStatus.fromJson(Map<String, Object?> json) => SourceStatus(
    lastRun: _time(json['lastRun']),
    lastSuccess: _time(json['lastSuccess']),
    lastError: json['lastError'] as String?,
  );

  final DateTime? lastRun;
  final DateTime? lastSuccess;

  /// Null when the last run worked.
  final String? lastError;

  Map<String, Object?> toJson() => {
    'lastRun': lastRun?.toIso8601String(),
    'lastSuccess': lastSuccess?.toIso8601String(),
    'lastError': lastError,
  };

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.parse(value) : null;

  @override
  List<Object?> get props => [lastRun, lastSuccess, lastError];
}

/// The Now card's sources: CEYPETCO's fuel prices, CBSL's USD/LKR and its
/// market prices, and HARTI's wholesale prices, which the phone reads itself
/// and keeps a history of, plus the holidays and the workflow's backup rates
/// the feed refresh stores. The phone also reads the PSC's announcements, for
/// the feed's job items. A source the data site's `switches.json` pauses isn't
/// called.
class NowRepository {
  NowRepository({
    required AppDatabase database,
    required this._ceypetco,
    required this._cbsl,
    required this._market,
    required this._edl,
    HartiWholesale? harti,
    Psc? psc,
    DataBranch? remote,
    DateTime Function()? now,
    Future<Map<String, String>> Function()? tamilNames,
  }) : _db = database,
       _harti = harti ?? HartiWholesale(),
       _psc = psc ?? Psc(),
       _remote = remote ?? DataBranch(),
       _now = now ?? DateTime.now,
       _tamilNames = tamilNames ?? _loadTamilNames;

  static const ceypetcoSource = 'ceypetco';
  static const cbslSource = 'cbsl';
  static const marketSource = 'cbsl-market';
  static const wholesaleSource = 'harti';
  static const powerSource = 'edlcare';
  static const pscSource = 'psc';

  /// Each place's area's outages as EDLCare last listed them.
  static const powerPath = 'phone/power-cuts.json';

  /// The load shedding schedule as EDLCare last listed it.
  static const schedulePath = 'phone/load-shedding.json';

  /// Each place's load shedding group, as last found from its point.
  static const groupsPath = 'phone/power-groups.json';

  /// How long a place's group is trusted before it is looked up again, as
  /// CEB can move feeders between groups; longer for a place in none, which
  /// takes every group's outlines to be sure of.
  static const groupCheck = Duration(days: 1);
  static const noGroupCheck = Duration(days: 7);
  static const _powerSetup = 'power.setup';

  /// Where the market prices the phone has read are kept.
  static const marketPath = 'phone/market-prices.json';

  /// CEYPETCO's past prices, as last read.
  static const fuelArchivePath = 'phone/fuel-archive.json';

  /// The archive gains a row or two a month, so it is read once a day; when it
  /// doesn't answer it is left alone for a while too.
  static const archiveRecheck = Duration(days: 1);
  static const archiveRetry = Duration(hours: 6);
  static const _archiveNext = 'fuel-archive.next';

  /// How many price reports one refresh reads at most: a fresh install reads
  /// the listing's few weeks.
  static const reportsPerRead = 15;

  /// How long a look at the listing lasts while the day's report isn't in.
  static const marketRecheck = Duration(hours: 2);

  /// Where the wholesale prices the phone has read are kept.
  static const wholesalePath = 'phone/wholesale-prices.json';

  /// How many bulletins one refresh reads at most, the newest first. The
  /// first read takes only the newest: the history starts there.
  static const bulletinsPerRead = 3;

  /// How long the PSC's homepage (about 130 KB) is left alone after a read
  /// that worked: it puts up a few announcements a week.
  static const pscRecheck = Duration(hours: 6);

  /// How far back each CBSL read goes: enough for the 30-day sheet.
  static const rateDays = 45;
  static const _lastRefresh = 'phone.lastRefresh';

  final AppDatabase _db;
  final Ceypetco _ceypetco;
  final Cbsl _cbsl;
  final CbslMarket _market;
  final EdlCare _edl;
  final HartiWholesale _harti;
  final Psc _psc;
  final DataBranch _remote;
  final DateTime Function() _now;
  final Future<Map<String, String>> Function() _tamilNames;
  Map<String, String>? _names;
  (DateTime?, MarketPrices)? _parsedMarket;

  /// Reads the sources when the last try is older than [maxAge].
  Future<void> refreshIfStale(
    Duration maxAge, {
    void Function()? onRead,
  }) async {
    final last = await _db.setting(_lastRefresh);
    if (last != null && _now().difference(DateTime.parse(last)) < maxAge) {
      return;
    }
    await refresh(onRead: onRead);
  }

  /// Reads the sources, each on its own: a failure is recorded with its source
  /// and stops neither the others nor the feed. They are read side by side,
  /// with [onRead] called as each is done, so a site that is slow to answer
  /// holds up only itself; the Central Bank's two share its site and take
  /// turns.
  Future<void> refresh({void Function()? onRead}) async {
    await _db.saveSetting(_lastRefresh, _now().toIso8601String());
    await _readSwitches();
    await Future.wait([
      for (final source in [
        _readFuel(),
        _readRates().then((_) => _readMarket()),
        _readWholesale(),
        _readPsc(),
        refreshPower().then((_) => refreshGroups()),
      ])
        source.whenComplete(() => onRead?.call()),
    ]);
  }

  Future<void> _readFuel() => _read(ceypetcoSource, () async {
    final prices = await _ceypetco.activePrices();
    await _db.saveFuelPrices([
      for (final price in prices)
        FuelPriceRow(
          product: price.product,
          effective: isoDay(price.effective),
          price: price.price,
        ),
    ]);
    await _readFuelArchive();
  });

  /// Reads CEYPETCO's past prices, back to last year's start: more than the
  /// longest graph shows. Without them the graphs draw what the gazettes say,
  /// so a failure isn't the source's.
  Future<void> _readFuelArchive() async {
    final now = _now();
    final next = DateTime.tryParse(await _db.setting(_archiveNext) ?? '');
    if (next != null && now.isBefore(next)) {
      return;
    }
    var wait = archiveRecheck;
    try {
      final archive = await _ceypetco.pastPrices(from: DateTime(now.year - 1));
      await _db.saveFile(
        FileRow(
          path: fuelArchivePath,
          body: jsonEncode(archive.toJson()),
          fetchedAt: now,
        ),
      );
    } on Exception {
      // The last copy stands.
      wait = archiveRetry;
    }
    await _db.saveSetting(_archiveNext, now.add(wait).toIso8601String());
  }

  Future<void> _readRates() => _read(cbslSource, () async {
    final today = _today();
    final rates = await _cbsl.usdRates(
      from: today.subtract(const Duration(days: rateDays)),
      to: today,
    );
    await _db.saveRates([
      for (final MapEntry(key: day, value: rate) in rates.entries)
        RateRow(day: isoDay(day), rate: rate),
    ]);
  });

  /// The places the phone watches for power cuts.
  Future<PowerSetup> powerSetup() async =>
      PowerSetup.fromJson(await _db.setting(_powerSetup));

  Future<void> savePowerSetup(PowerSetup setup) =>
      _db.saveSetting(_powerSetup, setup.toJson());

  /// CEB's provinces and a province's area offices, for picking a place's.
  Future<List<CebRegion>> powerProvinces() => _edl.provinces();

  Future<List<CebRegion>> powerAreas(String provinceId) =>
      _edl.areas(provinceId);

  /// The power cuts at each place set up, from its area's last listing and
  /// its load shedding group's schedule; null until a place has both an area
  /// and a point. Load shedding on now is listed in place of the map's cuts.
  Future<PowerNow?> powerNow() async {
    final places = (await powerSetup()).ready;
    if (places.isEmpty) {
      return null;
    }
    final now = _now();
    final areas = await _stored(powerPath, 'areas');
    final groups = await _stored(groupsPath, 'places');
    final schedule = await _schedule();
    PlaceCuts cutsAt(Place place) {
      final point = place.point!;
      // A group found for where the place was before it moved doesn't count.
      final group = switch (groups[place.id]) {
        {'point': final String at, 'group': final String group}
            when at == _pointKey(point) =>
          group,
        _ => null,
      };
      final cuts = [
        for (final cut in schedule)
          if (group != null && cut.group == group) cut,
      ];
      final onNow = [
        for (final cut in cuts)
          if (cut.onAt(now)) cut.asOutage,
      ];
      return PlaceCuts(
        place: place,
        group: group,
        outages: onNow.isNotEmpty
            ? onNow
            : outagesAt(
                outagesFrom(
                  areas[place.area!.id] as List<Object?>? ?? const [],
                ),
                point,
              ),
        ahead: [
          for (final cut in cuts)
            if (cut.start.isAfter(now)) cut,
        ],
      );
    }

    return PowerNow(
      places: [for (final place in places) cutsAt(place)],
      checked: (await status(powerSource)).lastSuccess,
      paused: (await paused()).contains(powerSource),
    );
  }

  /// Every group's load shedding slots as last listed; none on most days.
  Future<List<PlannedCut>> _schedule() async {
    final listed = (await _db.file(schedulePath))?.body;
    return listed == null ? const [] : parseSchedule(listed);
  }

  /// Reads the outages of each area a place is in, and the load shedding
  /// schedule (today and tomorrow, all groups). An area that fails keeps its
  /// last listing and is recorded as a failure; the schedule keeps its last
  /// listing quietly, so the map's check stands on its own.
  Future<void> refreshPower() async {
    final ids = (await powerSetup()).areaIds;
    if (ids.isEmpty) {
      return;
    }
    final today = _today();
    await _read(powerSource, () async {
      final held = await _stored(powerPath, 'areas');
      final areas = <String, Object?>{};
      Exception? failed;
      for (final id in ids) {
        try {
          final listed = jsonDecode(await _edl.outages(id)) as List<Object?>;
          outagesFrom(listed);
          areas[id] = listed;
        } on Exception catch (error) {
          failed = error;
          areas[id] = held[id];
        }
      }
      await _db.saveFile(
        FileRow(
          path: powerPath,
          body: jsonEncode({'areas': areas}),
          fetchedAt: _now(),
        ),
      );
      try {
        final body = await _edl.schedule(
          from: today,
          to: today.add(const Duration(days: 2)),
        );
        parseSchedule(body);
        await _db.saveFile(
          FileRow(path: schedulePath, body: body, fetchedAt: _now()),
        );
      } on Exception {
        // The last schedule stays; the next sync tries again.
      }
      if (failed case final failed?) {
        throw failed;
      }
    });
  }

  /// Finds each place's load shedding group from its point, on the phone:
  /// first the group it was in, then the groups of the other places, then
  /// the rest, one group's outlines at a time. A place's group is looked up
  /// again after [groupCheck] ([noGroupCheck] when it is in none) and when it
  /// moves. A lookup that fails keeps what was found before. Nothing is looked
  /// up while EDLCare is paused, or while no load shedding is scheduled: a
  /// group's outlines are about 200 KB, and finding a place can take them all.
  Future<void> refreshGroups() async {
    final places = (await powerSetup()).ready;
    if (places.isEmpty ||
        (await paused()).contains(powerSource) ||
        (await _schedule()).isEmpty) {
      return;
    }
    final held = await _stored(groupsPath, 'places');
    final now = _now();
    final found = <String, Object?>{};
    for (final place in places) {
      final key = _pointKey(place.point!);
      final last = held[place.id];
      if (!_groupDue(place, last, now)) {
        found[place.id] = last;
        continue;
      }
      final likely = [
        if (last case {'group': final String group}) group,
        for (final other in [...found.values, ...held.values])
          if (other case {'group': final String group}) group,
      ];
      try {
        found[place.id] = {
          'point': key,
          'group': await _groupAt(place.point!, likely),
          'checked': now.toIso8601String(),
        };
      } on Exception {
        if (last != null) {
          found[place.id] = last;
        }
      }
    }
    await _db.saveFile(
      FileRow(
        path: groupsPath,
        body: jsonEncode({'places': found}),
        fetchedAt: now,
      ),
    );
  }

  /// Whether any place's group is due to be looked up ([refreshGroups]).
  Future<bool> groupsDue() async {
    if ((await paused()).contains(powerSource) || (await _schedule()).isEmpty) {
      return false;
    }
    final held = await _stored(groupsPath, 'places');
    final now = _now();
    return (await powerSetup()).ready.any(
      (place) => _groupDue(place, held[place.id], now),
    );
  }

  /// Whether [place]'s group, [last] found, is due to be looked up again: it
  /// moved, or the lookup is older than [groupCheck] ([noGroupCheck] for a
  /// place in none).
  static bool _groupDue(Place place, Object? last, DateTime now) =>
      last is! Map<String, Object?> ||
      last['point'] != _pointKey(place.point!) ||
      last['checked'] is! String ||
      now.difference(DateTime.parse(last['checked']! as String)) >=
          (last['group'] == null ? noGroupCheck : groupCheck);

  /// The group whose outlines [point] is in, trying [likely] groups first,
  /// one at a time, then the rest [groupsAtOnce] at a time; null when it is
  /// in none.
  Future<String?> _groupAt(GeoPoint point, List<String> likely) async {
    Future<bool> isIn(String group) async =>
        inGroup(parseGroupOutlines(await _edl.groupOutlines(group)), point);
    final tried = <String>{};
    for (final group in likely) {
      if (tried.add(group) && await isIn(group)) {
        return group;
      }
    }
    final rest = [
      for (final group in loadSheddingGroups)
        if (!tried.contains(group)) group,
    ];
    for (var from = 0; from < rest.length; from += groupsAtOnce) {
      final batch = rest.skip(from).take(groupsAtOnce).toList();
      final found = await Future.wait([for (final group in batch) isIn(group)]);
      if (found.indexOf(true) case final at when at >= 0) {
        return batch[at];
      }
    }
    return null;
  }

  /// How many groups' outlines are read at once while looking for a place's
  /// group: quicker, and well inside EDLCare's limit of 90 requests.
  static const groupsAtOnce = 4;

  static String _pointKey(GeoPoint point) => '${point.lat},${point.lon}';

  /// What a power file keeps under [key]: each area's outages by area ID, or
  /// each place's group by place ID.
  Future<Map<String, Object?>> _stored(String path, String key) async {
    final body = (await _db.file(path))?.body;
    final json = body == null ? null : jsonDecode(body);
    final stored = json is Map<String, Object?> ? json[key] : null;
    return stored is Map<String, Object?> ? stored : const {};
  }

  /// Reads the price reports the phone doesn't have yet, newest first, unless
  /// the latest is in (today's, or Friday's at a weekend) or the listing was
  /// looked at lately.
  Future<void> _readMarket() async {
    final held = await marketPrices();
    final today = _today();
    final weekday = today.subtract(
      Duration(
        days: switch (today.weekday) {
          DateTime.saturday => 1,
          DateTime.sunday => 2,
          _ => 0,
        },
      ),
    );
    final latest = held.latest;
    final looked = (await status(marketSource)).lastRun;
    if ((latest != null && !latest.isBefore(weekday)) ||
        (looked != null && _now().difference(looked) < marketRecheck)) {
      return;
    }
    await _read(marketSource, () async {
      var prices = held;
      final wanted = [
        for (final day in await _market.listedDays())
          if (!prices.days.contains(day) && !prices.skipped.contains(day)) day,
      ];
      for (final day in wanted.take(reportsPerRead)) {
        try {
          prices = prices.withReport(day, await _market.report(day));
        } on FormatException {
          // Laid out some other way: not tried again.
          prices = prices.skipping(day);
        } on SourceException catch (error) {
          if (error.statusCode != 404) {
            rethrow;
          }
          prices = prices.skipping(day);
        }
        await _db.saveFile(
          FileRow(
            path: marketPath,
            body: jsonEncode(prices.toJson()),
            fetchedAt: _now(),
          ),
        );
      }
    });
  }

  /// Reads the bulletins out since the newest the phone has, unless today's
  /// is in or the listing was looked at lately.
  Future<void> _readWholesale() async {
    final held = await wholesalePrices();
    final latest = held.latest;
    final looked = (await status(wholesaleSource)).lastRun;
    if ((latest != null && !latest.isBefore(_today())) ||
        (looked != null && _now().difference(looked) < marketRecheck)) {
      return;
    }
    await _read(wholesaleSource, () async {
      var prices = held;
      final wanted = [
        for (final (day, path) in await _harti.listed())
          if ((latest == null || day.isAfter(latest)) &&
              !prices.skipped.contains(day))
            (day, path),
      ].take(latest == null ? 1 : bulletinsPerRead);
      for (final (day, path) in wanted) {
        try {
          prices = prices.withBulletin(day, await _harti.bulletin(path));
        } on FormatException {
          // Laid out some other way: not tried again.
          prices = prices.skipping(day);
        } on SourceException catch (error) {
          if (error.statusCode != 404) {
            rethrow;
          }
          prices = prices.skipping(day);
        }
        await _db.saveFile(
          FileRow(
            path: wholesalePath,
            body: jsonEncode(prices.toJson()),
            fetchedAt: _now(),
          ),
        );
      }
    });
  }

  /// The PSC's latest announcements, kept for the feed to make its job items
  /// from.
  Future<void> _readPsc() async {
    final last = (await status(pscSource)).lastSuccess;
    if (last != null && _now().difference(last) < pscRecheck) {
      return;
    }
    await _read(pscSource, () async {
      final announcements = await _psc.announcements();
      await _db.saveFile(
        FileRow(
          path: pscAnnouncementsPath,
          body: jsonEncode([for (final one in announcements) one.toJson()]),
          fetchedAt: _now(),
        ),
      );
    });
  }

  /// The wholesale prices the phone has read.
  Future<WholesalePrices> wholesalePrices() async =>
      WholesalePrices.fromJson((await _db.file(wholesalePath))?.body);

  Future<SourceStatus> status(String source) async {
    final value = await _db.setting('source.$source');
    return value == null
        ? const SourceStatus()
        : SourceStatus.fromJson(jsonDecode(value) as Map<String, Object?>);
  }

  /// The Now card, from what the phone has stored; [items] is the feed, for
  /// the LP gas list, the exam timetable and fuel gazettes.
  Future<NowData> load(List<FeedItem> items) async {
    final today = _today();
    final ceypetco = await status(ceypetcoSource);
    return buildNow(
      today: today,
      fuelRows: await _db.allFuelPrices(),
      fuelChecked: ceypetco.lastSuccess,
      fuelArchive: FuelArchive.fromJson(
        (await _db.file(fuelArchivePath))?.body,
      ),
      rates: await _db.allRates(),
      backupRates: (await _db.file('datasets/usd-lkr.json'))?.body,
      holidays: (await _db.file('datasets/holidays.json'))?.body,
      tamilNames: _names ??= await _tamilNames(),
      items: items,
      market: await marketPrices(),
      wholesale: await wholesalePrices(),
      power: await powerNow(),
      laugfs: (await _db.file(laugfsPath))?.body,
    );
  }

  /// The phone's sources `switches.json` pauses, as last read.
  Future<Set<String>> paused() async =>
      pausedSources((await _db.file(switchesPath))?.body);

  /// The market prices the phone has read, parsed again only when they change.
  Future<MarketPrices> marketPrices() async {
    final file = await _db.file(marketPath);
    final saved = file?.fetchedAt;
    if (_parsedMarket case (final known, final prices) when known == saved) {
      return prices;
    }
    final prices = MarketPrices.fromJson(file?.body);
    _parsedMarket = (saved, prices);
    return prices;
  }

  /// Every price CEYPETCO has given the phone, with the day each started.
  Future<List<FuelPriceRow>> fuelRows() => _db.allFuelPrices();

  /// Every holiday from today on, for the reminders.
  Future<List<HolidayNow>> upcomingHolidays() async => holidaysFrom(
    (await _db.file('datasets/holidays.json'))?.body,
    _today(),
    _names ??= await _tamilNames(),
  );

  /// Every source's health: the workflow's, from its status.json, and the
  /// ones the phone reads itself.
  Future<Health> health() async {
    final workflow = parseWorkflowStatus((await _db.file('status.json'))?.body);
    final paused = await this.paused();
    Future<SourceHealth> phone(String name, String source) async {
      final last = await status(source);
      return SourceHealth(
        name: name,
        source: source,
        lastRun: last.lastRun,
        lastSuccess: last.lastSuccess,
        lastError: last.lastError,
        onPhone: true,
        paused: paused.contains(source),
      );
    }

    return Health(
      workflowRan: workflow.ran,
      github: workflow.sources,
      phone: [
        await phone('Fuel prices', ceypetcoSource),
        await phone('USD/LKR', cbslSource),
        await phone('Market prices', marketSource),
        await phone('Wholesale prices', wholesaleSource),
        await phone('Jobs (PSC)', pscSource),
        if ((await powerSetup()).areaIds.isNotEmpty)
          await phone('Power cuts', powerSource),
      ],
    );
  }

  /// Reads `switches.json` from the data site. When it can't be read, or takes
  /// longer than the numbers should wait for it, the copy read before stays;
  /// when the site has none, nothing is paused.
  Future<void> _readSwitches() async {
    final held = await _db.file(switchesPath);
    try {
      final fetched = await _remote
          .get(switchesPath, etag: held?.etag)
          .timeout(const Duration(seconds: 10));
      if (fetched != null) {
        await _db.saveFile(
          FileRow(
            path: switchesPath,
            etag: fetched.etag,
            body: fetched.body,
            fetchedAt: _now(),
          ),
        );
      }
    } on DataBranchException catch (error) {
      if (error.statusCode == 404) {
        await _db.dropFile(switchesPath);
      }
    } on Exception {
      // The last copy stands.
    }
  }

  /// Reads [source] unless it is paused, recording how it went. A site that
  /// answers in another shape than expected counts as a failure too.
  Future<void> _read(String source, Future<void> Function() read) async {
    if ((await paused()).contains(source)) {
      return;
    }
    final before = await status(source);
    final now = _now();
    SourceStatus after;
    try {
      await read();
      after = SourceStatus(lastRun: now, lastSuccess: now);
    } on Object catch (error) {
      after = SourceStatus(
        lastRun: now,
        lastSuccess: before.lastSuccess,
        lastError: '$error',
      );
    }
    await _db.saveSetting('source.$source', jsonEncode(after.toJson()));
  }

  DateTime _today() {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  static Future<Map<String, String>> _loadTamilNames() async {
    final json = await rootBundle.loadString('assets/holidays_ta.json');
    return (jsonDecode(json) as Map<String, Object?>).cast<String, String>();
  }
}
