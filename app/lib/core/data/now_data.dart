import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/fuel_archive.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/core/format/labels.dart';

/// The fuels in the order the Now card lists them.
const fuelOrder = [
  'Petrol 92',
  'Petrol 95',
  'Diesel',
  'Super diesel',
  'Kerosene',
  'Industrial kerosene',
];

final class FuelNow extends Equatable {
  const FuelNow({
    required this.name,
    required this.price,
    required this.since,
    this.was,
  });

  final String name;
  final double price;

  /// The day this price started.
  final DateTime since;

  /// The price before it, when the phone or a gazette knows it.
  final double? was;

  @override
  List<Object?> get props => [name, price, since, was];
}

final class RateNow extends Equatable {
  const RateNow({required this.day, required this.rate});

  final DateTime day;

  /// Rupees for a dollar.
  final double rate;

  @override
  List<Object?> get props => [day, rate];
}

final class HolidayNow extends Equatable {
  const HolidayNow({
    required this.day,
    required this.name,
    this.tamil,
    this.tentative = false,
  });

  final DateTime day;
  final String name;
  final String? tamil;
  final bool tentative;

  @override
  List<Object?> get props => [day, name, tamil, tentative];
}

/// What the Now card shows.
final class NowData extends Equatable {
  const NowData({
    this.fuel = const [],
    this.fuelHistories = const {},
    this.fuelAsOf,
    this.fuelFromGazette = false,
    this.rates = const [],
    this.rateHistory = const [],
    this.ratesFromBackup = false,
    this.holidays = const [],
    this.allHolidays = const [],
    this.gas,
    this.laugfs,
    this.timetable,
    this.market = const MarketPrices(),
    this.wholesale = const WholesalePrices(),
    this.jobGazettes = const [],
    this.power,
  });

  final List<FuelNow> fuel;

  /// Each fuel's prices as far back as they are known, oldest first.
  final Map<String, List<PricePoint>> fuelHistories;

  /// When CEYPETCO last answered or, before it ever has, the date of the fuel
  /// gazette the prices come from.
  final DateTime? fuelAsOf;
  final bool fuelFromGazette;

  /// The last 30 days, newest first.
  final List<RateNow> rates;

  /// Every day known since January, oldest first.
  final List<PricePoint> rateHistory;

  /// The rates are the workflow's copy, because CBSL hasn't answered.
  final bool ratesFromBackup;

  /// The holidays left this year (next year's once this year's are over).
  final List<HolidayNow> holidays;

  /// Every holiday known, past ones and next year's too, for the calendar,
  /// oldest first.
  final List<HolidayNow> allHolidays;

  /// The latest LP gas price list (Litro's).
  final FeedItem? gas;

  /// Laugfs's LP gas prices.
  final GasTable? laugfs;

  /// The latest exam timetable.
  final FeedItem? timetable;

  /// The Central Bank's daily retail prices.
  final MarketPrices market;

  /// HARTI's daily wholesale prices.
  final WholesalePrices wholesale;

  /// The last weeks' job gazettes, newest first.
  final List<JobGazette> jobGazettes;

  /// Power cuts at the places watched; null until a place is set.
  final PowerNow? power;

  @override
  List<Object?> get props => [
    fuel,
    fuelHistories,
    fuelAsOf,
    fuelFromGazette,
    rates,
    rateHistory,
    ratesFromBackup,
    holidays,
    allHolidays,
    gas,
    laugfs,
    timetable,
    market,
    wholesale,
    jobGazettes,
    power,
  ];
}

/// Puts the Now card together from what the phone has stored. [today] is a day
/// (midnight); [fuelChecked] is when CEYPETCO last answered; [rates] are every
/// one read from CBSL.
NowData buildNow({
  required DateTime today,
  required List<FuelPriceRow> fuelRows,
  required DateTime? fuelChecked,
  required List<RateRow> rates,
  required String? backupRates,
  required String? holidays,
  required Map<String, String> tamilNames,
  required List<FeedItem> items,
  MarketPrices market = const MarketPrices(),
  WholesalePrices wholesale = const WholesalePrices(),
  PowerNow? power,
  String? laugfs,
  String? jobGazettes,
  FuelArchive fuelArchive = const FuelArchive(),
}) {
  final gazette = fuelRows.isEmpty ? _latest(items, _setsFuel) : null;
  final histories = {
    for (final name in {
      for (final row in fuelRows) shortLabel(row.product),
      if (gazette != null)
        for (final number in gazette.keyNumbers)
          if (fuelOrder.contains(shortLabel(number.label)))
            shortLabel(number.label),
    })
      name: fuelHistory(
        name,
        fuelRows,
        items,
        archive: fuelArchive.prices[name] ?? const [],
      ),
  };
  final monthAgo = today.subtract(const Duration(days: 30));
  final lately = _rates(rates, monthAgo);
  final allHolidays = holidaysFrom(holidays, tamilNames);
  return NowData(
    fuel: _fuelFrom(histories),
    fuelHistories: histories,
    fuelAsOf: gazette?.published ?? fuelChecked,
    fuelFromGazette: gazette != null,
    rates: lately.isNotEmpty ? lately : _backup(backupRates, monthAgo),
    rateHistory: rateHistory(backupRates, rates),
    ratesFromBackup: lately.isEmpty,
    holidays: _leftOfTheYear(allHolidays, today),
    allHolidays: allHolidays,
    gas: _latest(items, (item) => item.source == 'gas'),
    laugfs: GasTable.parse(laugfs),
    timetable: _latest(
      items,
      (item) => item.topic == 'exams' && item.data['kind'] == 'timetable',
    ),
    market: market,
    wholesale: wholesale,
    jobGazettes: jobGazettesFrom(jobGazettes),
    power: power,
  );
}

FeedItem? _latest(List<FeedItem> items, bool Function(FeedItem) test) {
  for (final item in items) {
    if (test(item)) {
      return item;
    }
  }
  return null;
}

/// Whether [item] is a gazette with fuel prices among its key numbers.
bool _setsFuel(FeedItem item) => item.keyNumbers.any(
  (number) => fuelOrder.contains(shortLabel(number.label)),
);

/// Each fuel's price now, as the last of its history.
List<FuelNow> _fuelFrom(Map<String, List<PricePoint>> histories) => _ordered([
  for (final MapEntry(key: name, value: points) in histories.entries)
    if (points.lastOrNull case PricePoint(:final day, :final value))
      FuelNow(
        name: name,
        price: value,
        since: day,
        was: points.length > 1 ? points[points.length - 2].value : null,
      ),
]);

List<FuelNow> _ordered(List<FuelNow> prices) => prices
  ..sort((a, b) {
    final first = fuelOrder.indexOf(a.name);
    final second = fuelOrder.indexOf(b.name);
    return (first < 0 ? 99 : first).compareTo(second < 0 ? 99 : second);
  });

List<RateNow> _rates(List<RateRow> rows, DateTime from) => [
  for (final row in rows)
    if (DateTime.parse(row.day) case final day when !day.isBefore(from))
      RateNow(day: day, rate: row.rate),
]..sort((a, b) => b.day.compareTo(a.day));

List<RateNow> _backup(String? body, DateTime from) {
  if (body == null) {
    return const [];
  }
  final json = jsonDecode(body) as Map<String, Object?>;
  return [
    for (final entry in (json['rates'] as List<Object?>? ?? const []).reversed)
      if (entry case {'date': final String date, 'rate': final num rate})
        if (!DateTime.parse(date).isBefore(from))
          RateNow(day: DateTime.parse(date), rate: rate.toDouble()),
  ];
}

/// The holidays in the workflow's `datasets/holidays.json`, oldest first, each
/// with its Tamil name when the app has one.
List<HolidayNow> holidaysFrom(String? body, Map<String, String> tamilNames) {
  if (body == null) {
    return const [];
  }
  final json = jsonDecode(body) as Map<String, Object?>;
  return [
    for (final entry in json['holidays'] as List<Object?>? ?? const [])
      if (entry case {'date': final String date, 'name': final String name})
        HolidayNow(
          day: DateTime.parse(date),
          name: name,
          tamil: tamilNames[name],
          tentative: (entry as Map<String, Object?>)['tentative'] == true,
        ),
  ]..sort((a, b) => a.day.compareTo(b.day));
}

/// The ones from [today] on.
List<HolidayNow> holidaysAhead(List<HolidayNow> holidays, DateTime today) => [
  for (final holiday in holidays)
    if (!holiday.day.isBefore(today)) holiday,
];

List<HolidayNow> _leftOfTheYear(List<HolidayNow> holidays, DateTime today) {
  final upcoming = holidaysAhead(holidays, today);
  if (upcoming.isEmpty) {
    return const [];
  }
  final year = upcoming.first.day.year;
  return [
    for (final holiday in upcoming)
      if (holiday.day.year == year) holiday,
  ];
}

/// USD/LKR's move over the last week, in percent: the latest rate against the
/// last one at least 7 days before it. Null without one that old, and for a
/// move under 0.05%, which would show as "0.0%" with an arrow.
double? weekMove(List<RateNow> rates) {
  if (rates.isEmpty) {
    return null;
  }
  final latest = rates.first;
  final weekBefore = latest.day.subtract(const Duration(days: 7));
  for (final rate in rates) {
    if (!rate.day.isAfter(weekBefore)) {
      final move = (latest.rate / rate.rate - 1) * 100;
      return move.abs() < 0.05 ? null : move;
    }
  }
  return null;
}
