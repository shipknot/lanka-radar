import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';
import 'package:lanka_radar/core/data/data_branch.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/fuel_archive.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/health.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/power_log.dart';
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

  @override
  List<Object?> get props => [lastRun, lastSuccess, lastError];
}

DateTime? _time(Object? value) =>
    value is String ? DateTime.parse(value) : null;

/// What EDLCare listed for an area, and when, unless an older version kept it.
typedef _Listing = ({List<Outage> outages, DateTime? read});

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

  /// EDLCare's other areas, read only while Power is open. A pause of
  /// [powerSource] stops it too; its failures are its own.
  static const aroundSource = 'edlcare-around';

  /// Each place's area's outages as EDLCare last listed them, and when.
  static const powerPath = 'phone/power-cuts.json';

  /// The outages of the areas around, thinned, and when each was read.
  static const aroundPath = 'phone/power-around.json';

  /// The cuts each place has had ([PowerLog]).
  static const powerLogPath = 'phone/power-log.json';

  /// How long an area around is left alone after it was read, and all of them
  /// after one refused.
  static const aroundRecheck = Duration(minutes: 15);

  /// How long an area's cuts are shown around a place.
  static const aroundFresh = Duration(hours: 2);

  /// How long a province's list of areas is trusted.
  static const regionRecheck = Duration(days: 7);

  /// The load shedding schedule as EDLCare last listed it.
  static const schedulePath = 'phone/load-shedding.json';

  /// How many days that listing covers: today and tomorrow. It is asked for
  /// from yesterday on, for a slot over midnight.
  static const _scheduleDays = 2;

  /// Each place's load shedding group, as last found from its point.
  static const groupsPath = 'phone/power-groups.json';

  /// How long the log of a place that was removed is kept, as it can be put
  /// back.
  static const _removedKept = Duration(days: 1);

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

  /// How long the PSC's list (about 80 KB) is left alone after a read that
  /// worked: it gains a few announcements a week.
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
  (String?, Map<String, _Listing>)? _parsedListings;

  /// The phone's time, or a test's.
  DateTime Function() get clock => _now;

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
    final listings = await _listings();
    final groups = await _stored(groupsPath, 'places');
    final schedule = await _schedule();
    final logs = await powerLogs();
    final checked = (await status(powerSource)).lastSuccess;
    PlaceCuts cutsAt(Place place) {
      final listing = listings[place.area!.id];
      final (:found, :group) = _groupOf(place, groups);
      final cuts = [
        for (final cut in schedule.slots)
          if (group != null && cut.group == group) cut,
      ];
      final onNow = [
        for (final cut in cuts)
          if (cut.onAt(now)) cut.asOutage,
      ];
      final outages = onNow.isNotEmpty
          ? onNow
          : outagesAt(listing?.outages ?? const [], place.point!);
      // Older versions kept a listing without the time it was read.
      final readAt = listing == null ? null : listing.read ?? checked;
      return PlaceCuts(
        place: place,
        group: group,
        checked: readAt,
        outages: outages,
        off: switch (outages.firstOrNull) {
          null => null,
          // A slot's own start, unless the power was off until then.
          Outage(from: final start?) =>
            logs[place.id]?.offAt(start) ?? (at: start, exact: true),
          Outage(:final start) =>
            logs[place.id]?.off ??
                (at: start ?? readAt ?? now, exact: start != null),
        },
        ahead: [
          for (final cut in cuts)
            if (cut.start.isAfter(now)) cut,
        ],
        gap: !(schedule.until?.isAfter(now) ?? false)
            ? SheddingGap.schedule
            : !found && schedule.slots.any((cut) => cut.onAt(now))
            ? SheddingGap.group
            : null,
      );
    }

    return PowerNow(
      places: [for (final place in places) cutsAt(place)],
      checked: checked,
      paused: (await paused()).contains(powerSource),
    );
  }

  /// What EDLCare last listed for each area a place is in, by its ID, parsed
  /// again only when it changes: an area's outlines can be 120 KB.
  Future<Map<String, _Listing>> _listings() async {
    final body = (await _db.file(powerPath))?.body;
    if (_parsedListings case (final known, final listings) when known == body) {
      return listings;
    }
    final read = await _stored(powerPath, 'read');
    final listings = {
      for (final MapEntry(key: area, value: entries) in (await _stored(
        powerPath,
        'areas',
      )).entries)
        if (entries is List<Object?>)
          area: (outages: outagesFrom(entries), read: _time(read[area])),
    };
    _parsedListings = (body, listings);
    return listings;
  }

  /// The load shedding group [place] was [found] in, null for one in none. What
  /// was found for where it was before it moved doesn't count.
  static ({bool found, String? group}) _groupOf(
    Place place,
    Map<String, Object?> groups,
  ) => switch (groups[place.id]) {
    {'point': final String at, 'group': final String? group}
        when at == _pointKey(place.point!) =>
      (found: true, group: group),
    _ => (found: false, group: null),
  };

  /// Every group's load shedding slots as last listed, none on most days, and
  /// until when that listing goes.
  Future<({List<PlannedCut> slots, DateTime? until})> _schedule() async =>
      switch (await _db.file(schedulePath)) {
        FileRow(:final body?, :final fetchedAt) => (
          slots: parseSchedule(body),
          until: DateTime(
            fetchedAt.year,
            fetchedAt.month,
            fetchedAt.day + _scheduleDays,
          ),
        ),
        _ => (slots: const <PlannedCut>[], until: null),
      };

  /// Whether load shedding is on somewhere, or still to come.
  Future<bool> _isSheddingDue() async {
    final now = _now();
    return (await _schedule()).slots.any((slot) => slot.end.isAfter(now));
  }

  /// The cuts each place has had, by its ID, for as long as it hasn't moved.
  Future<Map<String, PowerLog>> powerLogs() async {
    final held = await _stored(powerLogPath, 'places');
    return {
      for (final place in (await powerSetup()).ready)
        if (PowerLog.fromJson(held[place.id]) case final log?
            when log.spot == PowerLog.spotOf(place))
          place.id: log,
    };
  }

  /// Notes in each place's log what its area, one of [read], just listed, and
  /// the load shedding [slots] of its group that have started. From [slotsFrom]
  /// on these are all there are.
  Future<void> _logCuts(
    Set<String> read,
    Iterable<PlannedCut> slots, {
    DateTime? slotsFrom,
  }) async {
    final now = _now();
    final listings = await _listings();
    final groups = await _stored(groupsPath, 'places');
    final setup = await powerSetup();
    final held = await powerLogs();
    final logs = <String, Object?>{
      for (final MapEntry(key: id, :value) in (await _stored(
        powerLogPath,
        'places',
      )).entries)
        if (setup.place(id) == null)
          if (PowerLog.fromJson(value) case PowerLog(
            :final looked,
          ) when now.difference(looked) < _removedKept)
            id: value,
    };
    for (final place in setup.ready) {
      final area = place.area!.id;
      final group = _groupOf(place, groups).group;
      final log = !read.contains(area)
          ? held[place.id]
          : PowerLog.after(
              held[place.id],
              place,
              now: now,
              outages: outagesAt(
                listings[area]?.outages ?? const [],
                place.point!,
              ),
              slots: [
                for (final slot in slots)
                  if (group != null && slot.group == group) slot,
              ],
              slotsFrom: group == null ? null : slotsFrom,
            );
      if (log != null) {
        logs[place.id] = log.toJson();
      }
    }
    await _db.saveFile(
      FileRow(
        path: powerLogPath,
        body: jsonEncode({'places': logs}),
        fetchedAt: now,
      ),
    );
  }

  /// The look for cuts under way, and the areas it asks about.
  ({Set<String> areas, Future<void> done})? _looking;

  /// Reads the outages of each area a place is in, and the load shedding
  /// schedule (all groups). An area that fails keeps its last listing and is
  /// recorded as a failure; the schedule keeps its last listing quietly, so the
  /// map's check stands on its own. The app's refresh and the Power tab can
  /// both want this at once: EDLCare is asked for them together.
  Future<void> refreshPower() async {
    final areas = (await powerSetup()).areaIds;
    if (areas.isEmpty) {
      return;
    }
    if (_looking case (
      areas: final asked,
      :final done,
    ) when asked.containsAll(areas)) {
      return done;
    }
    final done = _lookForCuts(areas);
    _looking = (areas: areas, done: done);
    try {
      await done;
    } finally {
      if (identical(_looking?.done, done)) {
        _looking = null;
      }
    }
  }

  Future<void> _lookForCuts(Set<String> ids) => _read(powerSource, () async {
    final today = _today();
    final areas = <String, Object?>{};
    final read = <String, Object?>{};
    Exception? failed;
    for (final id in ids) {
      try {
        final listed = jsonDecode(await _edl.outages(id)) as List<Object?>;
        outagesFrom(listed);
        areas[id] = listed;
        read[id] = _now().toIso8601String();
      } on Exception catch (error) {
        failed = error;
      }
    }
    // What is kept now, as another look may have ended while this one ran.
    final held = await _stored(powerPath, 'areas');
    final heldRead = await _stored(powerPath, 'read');
    final watched = (await powerSetup()).areaIds;
    await _db.saveFile(
      FileRow(
        path: powerPath,
        body: jsonEncode({
          'areas': {for (final id in watched) id: areas[id] ?? held[id]},
          'read': {for (final id in watched) id: read[id] ?? heldRead[id]},
        }),
        fetchedAt: _now(),
      ),
    );
    final before = (await _schedule()).slots;
    final from = DateTime(today.year, today.month, today.day - 1);
    DateTime? listedFrom;
    try {
      final body = await _edl.schedule(
        from: from,
        to: DateTime(today.year, today.month, today.day + _scheduleDays),
      );
      parseSchedule(body);
      await _db.saveFile(
        FileRow(path: schedulePath, body: body, fetchedAt: _now()),
      );
      listedFrom = from;
    } on Exception {
      // The last schedule stays; the next sync tries again.
    }
    if (read.isNotEmpty) {
      await _logCuts(read.keys.toSet(), {
        // Days ago the phone may have been off when these came.
        for (final slot in before)
          if (slot.start.isBefore(from)) slot,
        ...(await _schedule()).slots,
      }, slotsFrom: listedFrom);
    }
    if (failed case final failed?) {
      throw failed;
    }
  });

  /// The cuts around [place]: its own area's, and those of the province's other
  /// areas as [refreshAround] last read them.
  Future<PowerAround> powerAround(Place place) async {
    final now = _now();
    final around = await _around();
    final listed = <String, _Listing>{
      for (final MapEntry(key: area, value: held) in around.areas.entries)
        if (held case {
          'read': final String read,
          'cuts': final List<Object?> cuts,
        })
          area: (outages: outagesFrom(cuts), read: DateTime.parse(read)),
      ...await _listings(),
    }..removeWhere((_, listing) => !_within(aroundFresh, listing.read));
    return PowerAround(
      cuts: cutsAround([
        for (final (:outages, :read) in listed.values)
          for (final outage in outages)
            // Work due to end since then has: when it hasn't, the next look
            // still lists it.
            if (outage.end case final end?
                when end.isBefore(now) && !end.isBefore(read!))
              ...const []
            else
              outage,
      ], place.point!),
      whole: switch (around.provinces[place.province?.id]) {
        {'areas': final List<Object?> areas} => areas.every(listed.containsKey),
        _ => false,
      },
    );
  }

  /// Reads what EDLCare lists for the other areas of [place]'s province, as
  /// the cuts near a place are often another area's: one after another, since
  /// it refuses four at once, the one read longest ago first, and each at most
  /// every [aroundRecheck]. It stops as soon as nobody is [looking], and at
  /// the first refusal, to leave EDLCare alone for as long. [onRead] is called
  /// after each.
  Future<void> refreshAround(
    Place place, {
    required bool Function() looking,
    void Function()? onRead,
  }) async {
    final province = place.province;
    final last = await status(aroundSource);
    if (province == null ||
        (last.lastError != null && _within(aroundRecheck, last.lastRun))) {
      return;
    }
    final own = (await powerSetup()).areaIds;
    await _read(aroundSource, pausedWith: powerSource, () async {
      final areas = await _provinceAreas(province.id);
      final held = (await _around()).areas;
      final read = {
        for (final area in areas)
          area: switch (held[area]) {
            {'read': final String read} => DateTime.parse(read),
            _ => DateTime(0),
          },
      };
      final due = [
        for (final area in areas)
          if (!own.contains(area) && !_within(aroundRecheck, read[area])) area,
      ]..sort((a, b) => read[a]!.compareTo(read[b]!));
      for (final area in due) {
        if (!looking()) {
          return;
        }
        final listed = jsonDecode(await _edl.outages(area)) as List<Object?>;
        final cuts = thinnedOutages(listed);
        outagesFrom(cuts);
        await _saveAround(
          area: (area, {'read': _now().toIso8601String(), 'cuts': cuts}),
        );
        onRead?.call();
      }
    });
  }

  /// The IDs of a province's areas, asked for again after [regionRecheck].
  Future<List<String>> _provinceAreas(String province) async {
    final held = (await _around()).provinces[province];
    if (held case {
      'read': final String read,
      'areas': final List<Object?> areas,
    } when _within(regionRecheck, DateTime.parse(read))) {
      return areas.cast();
    }
    final areas = [for (final area in await _edl.areas(province)) area.id];
    await _saveAround(
      province: (province, {'read': _now().toIso8601String(), 'areas': areas}),
    );
    return areas;
  }

  /// What is kept of the areas around, by area ID, and of the provinces'
  /// lists of areas, by province ID.
  Future<({Map<String, Object?> areas, Map<String, Object?> provinces})>
  _around() async {
    final body = (await _db.file(aroundPath))?.body;
    return switch (body == null ? null : jsonDecode(body)) {
      {
        'areas': final Map<String, Object?> areas,
        'provinces': final Map<String, Object?> provinces,
      } =>
        (areas: areas, provinces: provinces),
      _ => const (areas: <String, Object?>{}, provinces: <String, Object?>{}),
    };
  }

  /// Adds to what is kept of the areas around, without those too old to show.
  Future<void> _saveAround({
    (String, Object)? area,
    (String, Object)? province,
  }) async {
    final (:areas, :provinces) = await _around();
    await _db.saveFile(
      FileRow(
        path: aroundPath,
        body: jsonEncode({
          'areas': {
            for (final MapEntry(:key, :value) in areas.entries)
              if (value case {
                'read': final String read,
              } when _within(aroundFresh, DateTime.parse(read)))
                key: value,
            if (area case (final id, final listed)) id: listed,
          },
          'provinces': {
            ...provinces,
            if (province case (final id, final listed)) id: listed,
          },
        }),
        fetchedAt: _now(),
      ),
    );
  }

  bool _within(Duration span, DateTime? time) =>
      time != null && _now().difference(time) < span;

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
        !await _isSheddingDue()) {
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
    if ((await paused()).contains(powerSource) || !await _isSheddingDue()) {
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

  /// The PSC's calls for applications, kept for the feed.
  Future<void> _readPsc() async {
    final last = (await status(pscSource)).lastSuccess;
    if (last != null && _now().difference(last) < pscRecheck) {
      return;
    }
    await _read(pscSource, () async {
      final calls = await _psc.calls();
      await _db.saveFile(
        FileRow(path: pscCallsPath, body: jsonEncode(calls), fetchedAt: _now()),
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
      jobGazettes: (await _db.file(jobGazettesPath))?.body,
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
  Future<List<HolidayNow>> upcomingHolidays() async => holidaysAhead(
    holidaysFrom(
      (await _db.file('datasets/holidays.json'))?.body,
      _names ??= await _tamilNames(),
    ),
    _today(),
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
        await phone('US dollar', cbslSource),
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

  /// Reads [source] unless it is paused, or [pausedWith] is, recording how it
  /// went. A site that answers in another shape than expected counts as a
  /// failure too.
  Future<void> _read(
    String source,
    Future<void> Function() read, {
    String? pausedWith,
  }) async {
    if ((await paused()).intersection({source, ?pausedWith}).isNotEmpty) {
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
