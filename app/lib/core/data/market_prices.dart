import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/market_report.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/labels.dart';

/// The markets food can be shown for. Negombo is the fourth in the report, but
/// it has prices for fish only.
const foodMarkets = ['Pettah', 'Narahenpita', 'Dambulla'];

/// The market shown until another is picked.
const defaultFoodMarket = 'Pettah';

/// Where the price of a good comes from when the market picked has none, in
/// order. Fish is at Negombo and Narahenpita only.
const _elsewhere = ['Pettah', 'Negombo', 'Narahenpita', 'Dambulla'];

/// Other names people search for.
const _aliases = {
  'Papaw': 'papaya',
  'Red Dhal': 'dal lentils parippu',
  'Coconut (Avg.)': 'pol',
  'Sprat (Imp)': 'haal masso',
  'Katta (Imp)': 'dried fish',
};

/// A good in the Central Bank's Daily Price Report, with its retail prices.
final class MarketGood extends Equatable {
  const MarketGood({
    required this.name,
    required this.unit,
    required this.section,
    this.prices = const {},
  });

  final String name;

  /// kg, l, nut or each.
  final String unit;
  final String section;

  /// Each market's prices, oldest first; days the market had none left out.
  final Map<String, List<PricePoint>> prices;

  /// "a kilo", "a litre" or "each": what a price is for.
  String get aUnit => switch (unit) {
    'kg' => 'a kilo',
    'l' => 'a litre',
    'nut' || 'each' => 'each',
    _ => 'a $unit',
  };

  /// What search matches it by.
  String get searchText =>
      '$name ${foodName(name)} ${_aliases[name] ?? ''} $section market';

  /// Its price on report day [day] at [market], or else at the first other
  /// market that had one; null when none did.
  MarketQuote? quoteOn(DateTime day, {String market = defaultFoodMarket}) {
    for (final market in {market, ..._elsewhere}) {
      final points = prices[market] ?? const <PricePoint>[];
      if (points.isNotEmpty && points.last.day == day) {
        return MarketQuote(good: this, market: market, points: points);
      }
    }
    return null;
  }

  @override
  List<Object?> get props => [name, unit, section, prices];
}

/// A good's prices at one market, up to the latest report.
final class MarketQuote extends Equatable {
  const MarketQuote({
    required this.good,
    required this.market,
    required this.points,
  });

  final MarketGood good;
  final String market;

  /// Oldest first, never empty.
  final List<PricePoint> points;

  double get price => points.last.value;

  @override
  List<Object?> get props => [good, market, points];
}

/// The market prices the phone has read from the Central Bank's reports, kept
/// as JSON: each good's prices are columns by day.
final class MarketPrices extends Equatable {
  const MarketPrices({
    this.days = const [],
    this.goods = const [],
    this.skipped = const [],
  });

  factory MarketPrices.fromJson(String? body) {
    if (body == null) {
      return const MarketPrices();
    }
    final json = jsonDecode(body) as Map<String, Object?>;
    final days = [
      for (final day in json['days'] as List<Object?>? ?? const [])
        if (day is String) DateTime.parse(day),
    ];
    return MarketPrices(
      days: days,
      skipped: [
        for (final day in json['skipped'] as List<Object?>? ?? const [])
          if (day is String) DateTime.parse(day),
      ],
      goods: [
        for (final item in json['items'] as List<Object?>? ?? const [])
          if (item case {
            'name': final String name,
            'unit': final String unit,
            'section': final String section,
            'prices': final Map<String, Object?> prices,
          })
            MarketGood(
              name: name,
              unit: unit,
              section: section,
              prices: {
                for (final MapEntry(key: market, value: column)
                    in prices.entries)
                  if (column is List<Object?>)
                    market: [
                      for (final (index, price) in column.indexed)
                        if (price is num && index < days.length)
                          PricePoint(days[index], price.toDouble()),
                    ],
              },
            ),
      ],
    );
  }

  /// Report days, oldest first.
  final List<DateTime> days;

  /// In the report's order.
  final List<MarketGood> goods;

  /// Listed reports that couldn't be read, so they aren't tried again.
  final List<DateTime> skipped;

  /// The latest report's day.
  DateTime? get latest => days.lastOrNull;

  /// The goods priced in the latest report, in the report's order: at [market],
  /// or elsewhere for those it had no price for.
  List<MarketQuote> quotes({String market = defaultFoodMarket}) {
    final latest = this.latest;
    if (latest == null) {
      return const [];
    }
    return [for (final good in goods) ?good.quoteOn(latest, market: market)];
  }

  /// With [day]'s report added, or put in place of what that day had.
  MarketPrices withReport(DateTime day, List<ReportRow> rows) {
    final goods = {for (final good in this.goods) good.name: good};
    for (final row in rows) {
      final prices = {
        for (final MapEntry(key: market, value: points)
            in goods[row.name]?.prices.entries ??
                const <MapEntry<String, List<PricePoint>>>[])
          market: [
            for (final point in points)
              if (point.day != day) point,
          ],
      };
      for (final MapEntry(key: market, value: price) in row.retail.entries) {
        if (price != null) {
          (prices[market] ??= []).add(PricePoint(day, price));
        }
      }
      for (final points in prices.values) {
        points.sort((a, b) => a.day.compareTo(b.day));
      }
      goods[row.name] = MarketGood(
        name: row.name,
        unit: row.unit,
        section: row.section,
        prices: prices,
      );
    }
    return MarketPrices(
      days: {...days, day}.toList()..sort(),
      goods: goods.values.toList(),
      skipped: skipped,
    );
  }

  /// With [day]'s report marked as not readable.
  MarketPrices skipping(DateTime day) =>
      MarketPrices(days: days, goods: goods, skipped: [...skipped, day]);

  Map<String, Object?> toJson() => {
    'days': [for (final day in days) isoDay(day)],
    'skipped': [for (final day in skipped) isoDay(day)],
    'items': [
      for (final good in goods)
        {
          'name': good.name,
          'unit': good.unit,
          'section': good.section,
          'prices': {
            for (final MapEntry(key: market, value: points)
                in good.prices.entries)
              market: _column(points),
          },
        },
    ],
  };

  /// [points] as a column with a price or null for each of [days].
  List<double?> _column(List<PricePoint> points) {
    final byDay = {for (final point in points) point.day: point.value};
    return [for (final day in days) byDay[day]];
  }

  @override
  List<Object?> get props => [days, goods, skipped];
}
