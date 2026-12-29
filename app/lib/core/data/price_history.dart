import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/rate_moves.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/labels.dart';

/// A price on a day.
final class PricePoint extends Equatable {
  const PricePoint(this.day, this.value);

  final DateTime day;
  final double value;

  @override
  List<Object?> get props => [day, value];
}

/// CEYPETCO's price list, its archive and the gazettes can date one change this
/// many days apart.
const _sameChange = 7;

/// A fuel's prices over time, oldest first, up to the one in force: [archive]
/// (CEYPETCO's own record), the fuel revision gazettes since it ends, and what
/// CEYPETCO told the phone, which wins on the same day.
List<PricePoint> fuelHistory(
  String name,
  List<FuelPriceRow> rows,
  List<FeedItem> items, {
  List<PricePoint> archive = const [],
}) {
  final byDay = {for (final point in archive) point.day: point.value};
  final archived = archive.lastOrNull?.day;
  final gazetted = <({PricePoint point, double? before})>[];
  for (final item in items) {
    final day = dayOf(item.effective ?? item.published);
    if (item.topic != 'prices' ||
        (archived != null && !day.isAfter(archived))) {
      continue;
    }
    for (final number in item.keyNumbers) {
      if (shortLabel(number.label) == name) {
        byDay[day] = number.value;
        gazetted.add((
          point: PricePoint(day, number.value),
          before: number.previous,
        ));
      }
    }
  }
  PricePoint? listed;
  for (final row in rows) {
    if (shortLabel(row.product) == name) {
      final day = dayOf(DateTime.parse(row.effective));
      byDay[day] = row.price;
      if (listed == null || day.isAfter(listed.day)) {
        listed = PricePoint(day, row.price);
      }
    }
  }
  final points = changes(_points(byDay));
  final inForce = listed ?? points.lastOrNull;
  if (inForce == null) {
    return const [];
  }
  bool isIt(PricePoint point) =>
      point.value == inForce.value &&
      daysBetween(point.day, inForce.day).abs() <= _sameChange;
  final earlier = [
    for (final point in points)
      if (point.day.isBefore(inForce.day)) point,
  ];
  // The price in force starts when CEYPETCO's price list says. One it lists
  // anew much later, at the same price, has been in force since the first time.
  while (earlier.isNotEmpty && isIt(earlier.last)) {
    earlier.removeLast();
  }
  // Few changes are gazetted, but a gazette names the price it replaced.
  if (archive.isEmpty) {
    final before = gazetted.where((it) => isIt(it.point)).firstOrNull?.before;
    final eve = DateTime(
      inForce.day.year,
      inForce.day.month,
      inForce.day.day - 1,
    );
    if (before != null && (earlier.lastOrNull?.day.isBefore(eve) ?? true)) {
      earlier.add(PricePoint(eve, before));
    }
  }
  return changes([...earlier, inForce]);
}

/// [points] (oldest first) without the days that repeat the price before.
List<PricePoint> changes(List<PricePoint> points) => [
  for (final (index, point) in points.indexed)
    if (index == 0 || point.value != points[index - 1].value) point,
];

/// USD/LKR by day, oldest first: the workflow's copy of CBSL's rates since
/// January ([dataset], `datasets/usd-lkr.json`) with the rates the phone read
/// from CBSL itself, which win on the same day.
List<PricePoint> rateHistory(String? dataset, List<RateRow> phone) => _points({
  for (final MapEntry(key: day, value: rate) in datasetRates(dataset).entries)
    dayOf(DateTime.parse(day)): rate,
  for (final row in phone) dayOf(DateTime.parse(row.day)): row.rate,
});

/// What a [size] cylinder has cost in [district] over Litro's price lists,
/// oldest first.
List<PricePoint> gasHistory(
  List<FeedItem> items,
  String district,
  String size,
) => _points({
  for (final list in items)
    if (list.source == 'gas')
      for (final price
          in gasPrices([list], district)?.prices ?? const <GasPrice>[])
        if (price.size == size)
          dayOf(list.effective ?? list.published): price.price,
});

/// Where a price that moves most days stood a week before the latest one in
/// [points]: [week] is false when the nearest day known is much further back,
/// or less than a week is known. Null for a single price.
({PricePoint point, bool week})? weekBefore(List<PricePoint> points) {
  if (points.length < 2) {
    return null;
  }
  final latest = points.last.day;
  final weekAgo = DateTime(latest.year, latest.month, latest.day - 7);
  final point =
      points.reversed
          .where((point) => !point.day.isAfter(weekAgo))
          .firstOrNull ??
      points.first;
  // Three days more, for a report missed over a weekend or a holiday.
  final days = daysBetween(point.day, latest);
  return (point: point, week: days >= 7 && days <= 10);
}

/// The gazettes about prices among [items]. The gas companies' own price lists
/// aren't.
List<FeedItem> priceOrders(List<FeedItem> items) => [
  for (final item in items)
    if (item.topic == 'prices' && !isGasList(item)) item,
];

/// The prices price orders set for goods other than fuel, by the good's name,
/// each oldest first.
Map<String, List<PricePoint>> goodsHistory(List<FeedItem> items) {
  final goods = <String, Map<DateTime, double>>{};
  for (final item in priceOrders(items)) {
    for (final number in item.keyNumbers) {
      final name = shortLabel(number.label);
      if (!fuelOrder.contains(name)) {
        goods.putIfAbsent(
          name,
          () => {},
        )[dayOf(item.effective ?? item.published)] = number.value;
      }
    }
  }
  return {
    for (final MapEntry(key: name, value: byDay) in goods.entries)
      name: _points(byDay),
  };
}

/// The latest price order for each good in [goodsHistory], by the good's
/// name: the one that set its current price.
Map<String, FeedItem> goodsOrders(List<FeedItem> items) {
  final orders = <String, FeedItem>{};
  for (final item in priceOrders(items)) {
    final day = dayOf(item.effective ?? item.published);
    for (final number in item.keyNumbers) {
      final name = shortLabel(number.label);
      final held = orders[name];
      if (!fuelOrder.contains(name) &&
          (held == null ||
              day.isAfter(dayOf(held.effective ?? held.published)))) {
        orders[name] = item;
      }
    }
  }
  return orders;
}

/// The points from [from] on, keeping the one in force at [from] so a step
/// chart starts at the right level.
List<PricePoint> since(List<PricePoint> points, DateTime from) {
  final earlier = [
    for (final point in points)
      if (point.day.isBefore(from)) point,
  ];
  final kept = [
    for (final point in points)
      if (!point.day.isBefore(from)) point,
  ];
  final startsThen = kept.isNotEmpty && kept.first.day == from;
  return [
    if (earlier.isNotEmpty && !startsThen) PricePoint(from, earlier.last.value),
    ...kept,
  ];
}

List<PricePoint> _points(Map<DateTime, double> byDay) => [
  for (final day in byDay.keys.toList()..sort()) PricePoint(day, byDay[day]!),
];
