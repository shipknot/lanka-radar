import 'dart:async';
import 'dart:convert';

import 'package:lanka_radar/core/data/data_branch.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/psc_jobs.dart';
import 'package:lanka_radar/core/data/rate_moves.dart';
import 'package:lanka_radar/core/data/search_text.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';

/// Runs work that would hold the screen up: `Isolate.run` in the app, on
/// another thread.
typedef Apart = Future<T> Function<T>(FutureOr<T> Function() work);

/// Runs it in place: in the background sync, which has no screen, and in
/// tests, whose clock doesn't wait for other threads.
Future<T> inPlace<T>(FutureOr<T> Function() work) async => work();

/// The feed: items stored on the phone, refreshed from the data branch.
///
/// A refresh reads `months/index.json` and downloads only the months whose hash
/// changed, newest first, so a fresh install shows the latest items while the
/// rest of the year fills in. The gazettes' text, for search inside them, comes
/// the same way from `texts/index.json`. Datasets and status come along with
/// ETags. If a download fails, everything stored so far stays, and the next
/// refresh picks up where this one stopped.
class FeedRepository {
  FeedRepository({
    required AppDatabase database,
    required DataBranch remote,
    this._apart = inPlace,
    DateTime Function()? now,
  }) : _db = database,
       _branch = remote,
       _now = now ?? DateTime.now;

  static const indexPath = 'months/index.json';
  static const textsIndexPath = 'texts/index.json';
  static const usdLkrPath = 'datasets/usd-lkr.json';
  static const documents = [
    'datasets/holidays.json',
    usdLkrPath,
    laugfsPath,
    jobGazettesPath,
    'status.json',
  ];

  final AppDatabase _db;
  final DataBranch _branch;
  final Apart _apart;
  final DateTime Function() _now;

  static const _lastVisit = 'lastVisit';
  static const _gasDistrict = 'gas.district';
  static const _wholesaleCentre = 'wholesale.centre';
  static const _foodMarket = 'food.market';
  static const _picked = 'topics.picked';
  static const _recent = 'search.recent';

  /// How many recent searches are kept.
  static const recentKept = 5;

  /// The rows [watchItems] gave last, and the items they were read into.
  List<ItemRow> _rowsHeld = const [];
  List<FeedItem> _itemsHeld = const [];

  /// Every stored item, newest first. A change reads only the items it
  /// touched again, and one that touched none gives the same list, so the
  /// screens can tell at once that nothing is new.
  Stream<List<FeedItem>> watchItems() => _db.watchItems().map(_itemsIn);

  List<FeedItem> _itemsIn(List<ItemRow> rows) {
    final held = {for (final (index, row) in _rowsHeld.indexed) row.id: index};
    final items = <FeedItem>[];
    var same = rows.length == _rowsHeld.length;
    for (final (index, row) in rows.indexed) {
      final at = held[row.id];
      final known = at != null && _rowsHeld[at] == row;
      items.add(known ? _itemsHeld[at] : _item(row));
      same &= known && at == index;
    }
    _rowsHeld = rows;
    return same ? _itemsHeld : _itemsHeld = items;
  }

  /// Stored items whose headlines, issuer or number have a word starting with
  /// every word of [query], in any case; newest first.
  Future<List<FeedItem>> search(String query) async {
    final words = queryWords(query);
    if (words.isEmpty) {
      return const [];
    }
    return [for (final row in await _db.search(words)) _item(row)];
  }

  /// Items found by their text alone: every word of [query] starts a word in
  /// it. Those in [excluding] (found by their title) are left out. Newest
  /// first, each with the line of text around the first word.
  Future<List<TextHit>> searchInside(
    String query, {
    Set<String> excluding = const {},
  }) async {
    final words = queryWords(query);
    if (words.isEmpty) {
      return const [];
    }
    return [
      for (final (row, text) in await _db.searchTexts(
        words,
        excluding: excluding,
      ))
        TextHit(_item(row), lineAround(text.body, words) ?? ''),
    ];
  }

  Future<FeedItem?> item(String id) async {
    final row = await _db.item(id);
    return row == null ? null : _item(row);
  }

  /// The stored items among [ids]; those no longer stored are left out.
  Future<List<FeedItem>> items(List<String> ids) async => ids.isEmpty
      ? const []
      : [for (final row in await _db.itemsWithIds(ids)) _item(row)];

  /// Items first stored at or after [time] (by a refresh that started then).
  Future<List<FeedItem>> itemsSeenSince(DateTime time) async => [
    for (final row in await _db.itemsSeenSince(time)) _item(row),
  ];

  /// Re-reads the stored items, which a background sync may have changed.
  void notifyExternalChanges() => _db.notifyExternalChanges();

  /// Makes the workflow's USD/LKR move items from the rates the phone read from
  /// CBSL, for the days the workflow's copy of the rates doesn't reach yet, and
  /// drops those it has caught up with: if it found the move too, its own item
  /// comes in the month files under the same ID. Adds the PSC's calls for
  /// applications too, and drops its other announcements: the workflow and
  /// earlier versions took its lists of people already appointed for jobs.
  Future<void> updatePhoneItems() async {
    final dataset = datasetRates((await _db.file(usdLkrPath))?.body);
    final last = dataset.isEmpty ? null : (dataset.keys.toList()..sort()).last;
    if (last != null) {
      await _db.dropPhoneRatesThrough(last);
    }
    final rates = {
      for (final row in await _db.allRates()) row.day: row.rate,
      // Where both have a day, the workflow's rate, so both find the same moves.
      ...dataset,
    };
    final calls = (await _db.file(pscCallsPath))?.body;
    final now = _now();
    await _db.addPhoneItems([
      for (final move in weeklyMoves(rates))
        if (last == null || move.day.compareTo(last) > 0)
          _row(moveItem(move), AppDatabase.phoneMonth, now),
      if (calls != null)
        for (final call in jsonDecode(calls) as List<Object?>)
          _row(call! as Map<String, Object?>, AppDatabase.phoneMonth, now),
    ]);
    await _db.dropItems([
      for (final row in await _db.itemsNamed(pscIdPrefix))
        if (!isPscCall(_item(row).headlineEn)) row.id,
    ]);
  }

  /// The last searches, newest first.
  Future<List<String>> recentSearches() async {
    final value = await _db.setting(_recent);
    return value == null
        ? const []
        : [...(jsonDecode(value) as List<Object?>).whereType<String>()];
  }

  /// Keeps [query] at the top of the recent searches.
  Future<void> rememberSearch(String query) async {
    final kept = query.trim();
    if (kept.isEmpty) {
      return;
    }
    final recent = [
      kept,
      for (final other in await recentSearches())
        if (other.toLowerCase() != kept.toLowerCase()) other,
    ].take(recentKept).toList();
    await _db.saveSetting(_recent, jsonEncode(recent));
  }

  Future<void> forgetSearch(String query) async {
    final recent = [
      for (final other in await recentSearches())
        if (other != query) other,
    ];
    await _db.saveSetting(_recent, jsonEncode(recent));
  }

  /// The district whose LP gas prices are shown.
  Future<String> gasDistrict() async =>
      await _db.setting(_gasDistrict) ?? defaultGasDistrict;

  Future<void> setGasDistrict(String district) =>
      _db.saveSetting(_gasDistrict, district);

  /// The economic centre whose wholesale vegetable prices are shown.
  Future<String> wholesaleCentre() async =>
      await _db.setting(_wholesaleCentre) ?? defaultWholesaleCentre;

  Future<void> setWholesaleCentre(String centre) =>
      _db.saveSetting(_wholesaleCentre, centre);

  /// The market whose food prices are shown.
  Future<String> foodMarket() async =>
      await _db.setting(_foodMarket) ?? defaultFoodMarket;

  Future<void> setFoodMarket(String market) =>
      _db.saveSetting(_foodMarket, market);

  /// The feed's topics picked to follow; null for all of them.
  Future<Set<String>?> pickedTopics() async => switch (await _db.setting(
    _picked,
  )) {
    final String picked => {...picked.split(',').where((it) => it.isNotEmpty)},
    null => null,
  };

  Future<void> setPickedTopics(Set<String>? topics) => topics == null
      ? _db.deleteSetting(_picked)
      : _db.saveSetting(_picked, topics.join(','));

  /// When the feed was last left, if ever: items that arrived after it are new.
  Future<DateTime?> lastVisit() async {
    final value = await _db.setting(_lastVisit);
    return value == null ? null : DateTime.parse(value);
  }

  Future<void> saveVisit(DateTime time) =>
      _db.saveSetting(_lastVisit, time.toIso8601String());

  /// When the last refresh finished, if one ever did.
  Future<DateTime?> lastRefresh() async =>
      (await _db.file(indexPath))?.fetchedAt;

  /// Refreshes when the last refresh is older than [maxAge]; true if it did.
  Future<bool> refreshIfStale(Duration maxAge) async {
    final last = await lastRefresh();
    if (last != null && _now().difference(last) < maxAge) {
      return false;
    }
    await refresh();
    return true;
  }

  Future<void> refresh() async {
    final now = _now();
    final known = await _db.file(indexPath);
    final index = await _branch.get(indexPath, etag: known?.etag);
    if (index != null) {
      final months = _months(index.body);
      final held = await _db.monthHashes();
      for (final (:month, :hash) in months) {
        if (held[month] == hash) {
          continue;
        }
        final path = AppDatabase.monthPath(month);
        final file = await _branch.get(path);
        if (file == null) {
          continue;
        }
        await _db.replaceMonth(
          month,
          await _rows(file.body, month, now),
          FileRow(path: path, hash: hash, fetchedAt: now),
        );
      }
      await _db.keepMonths({for (final entry in months) entry.month});
    }
    await _refreshTexts(now);
    for (final path in documents) {
      final held = await _db.file(path);
      final Fetched? fetched;
      try {
        fetched = await _branch.get(path, etag: held?.etag);
      } on DataBranchException catch (error) {
        if (error.statusCode != 404) {
          rethrow;
        }
        // A dataset the workflow hasn't written yet.
        continue;
      }
      if (fetched != null) {
        await _db.saveFile(
          FileRow(
            path: path,
            etag: fetched.etag,
            body: fetched.body,
            fetchedAt: now,
          ),
        );
      }
    }
    // Saved last, so a refresh that failed part way asks for the index again.
    await _db.saveFile(
      FileRow(
        path: indexPath,
        etag: index != null ? index.etag : known?.etag,
        fetchedAt: now,
      ),
    );
  }

  /// The months of gazette text whose hash changed. The index is saved last,
  /// so a refresh that failed part way asks for it again.
  Future<void> _refreshTexts(DateTime now) async {
    final known = await _db.file(textsIndexPath);
    final Fetched? index;
    try {
      index = await _branch.get(textsIndexPath, etag: known?.etag);
    } on DataBranchException catch (error) {
      if (error.statusCode != 404) {
        rethrow;
      }
      // The workflow hasn't written any text yet.
      return;
    }
    if (index == null) {
      return;
    }
    final months = _months(index.body);
    final held = await _db.textHashes();
    for (final (:month, :hash) in months) {
      if (held[month] == hash) {
        continue;
      }
      final path = AppDatabase.textPath(month);
      final file = await _branch.get(path);
      if (file == null) {
        continue;
      }
      await _db.replaceTextMonth(
        month,
        await _textRows(file.body, month),
        FileRow(path: path, hash: hash, fetchedAt: now),
      );
    }
    await _db.keepTextMonths({for (final entry in months) entry.month});
    await _db.saveFile(
      FileRow(path: textsIndexPath, etag: index.etag, fetchedAt: now),
    );
  }

  Future<List<TextsCompanion>> _textRows(String body, String month) =>
      _apart(() {
        final json = jsonDecode(body) as Map<String, Object?>;
        return [
          for (final MapEntry(key: id, :value)
              in (json['texts']! as Map<String, Object?>).entries)
            if (value is String)
              TextsCompanion.insert(
                id: id,
                month: month,
                search: searchWords(value),
                body: value,
              ),
        ];
      });

  static FeedItem _item(ItemRow row) => FeedItem.fromJson(
    jsonDecode(row.json) as Map<String, Object?>,
    firstSeen: row.firstSeen,
  );

  static List<({String month, String hash})> _months(String body) {
    final json = jsonDecode(body) as Map<String, Object?>;
    return [
      for (final entry in json['months']! as List<Object?>)
        if (entry case {'month': final String month, 'hash': final String hash})
          (month: month, hash: hash),
    ];
  }

  Future<List<ItemsCompanion>> _rows(String body, String month, DateTime now) =>
      _apart(() {
        final json = jsonDecode(body) as Map<String, Object?>;
        return [
          for (final raw in json['items']! as List<Object?>)
            _row(raw! as Map<String, Object?>, month, now),
        ];
      });

  static ItemsCompanion _row(
    Map<String, Object?> json,
    String month,
    DateTime now,
  ) {
    final item = FeedItem.fromJson(json);
    return ItemsCompanion.insert(
      id: item.id,
      month: month,
      published: json['published']! as String,
      topic: item.topic,
      search: searchText(item),
      json: jsonEncode(json),
      firstSeen: now,
    );
  }
}
