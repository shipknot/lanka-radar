import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/dates.dart';

/// CEYPETCO's record of past fuel prices, by fuel: the day each price started.
/// Its price list has today's prices only, and not every change is gazetted.
final class FuelArchive extends Equatable {
  const FuelArchive([this.prices = const {}]);

  /// CEYPETCO's answer: a row for each day something changed, with every fuel's
  /// price in the order of [_columns]. Kept from [from] on.
  factory FuelArchive.parse(String body, {required DateTime from}) {
    final json = jsonDecode(body);
    final days = <(DateTime, List<Object?>)>[
      if (json case {'data': final List<Object?> rows})
        for (final row in rows)
          if (row case {
            'kind': 'fuel',
            'sortKey': final int key,
            'values': final List<Object?> values,
          })
            (DateTime(key ~/ 10000, key ~/ 100 % 100, key % 100), values),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (days.isEmpty) {
      throw const FormatException('CEYPETCO listed no past prices');
    }
    return FuelArchive({
      for (final (column, name) in _columns.indexed)
        name: since(
          changes([
            for (final (day, values) in days)
              if (column < values.length)
                if (double.tryParse('${values[column]}') case final price?)
                  PricePoint(day, price),
          ]),
          from,
        ),
    });
  }

  /// What [toJson] wrote; nothing until the archive has been read.
  factory FuelArchive.fromJson(String? body) {
    if (body == null) {
      return const FuelArchive();
    }
    final json = jsonDecode(body) as Map<String, Object?>;
    return FuelArchive({
      for (final MapEntry(key: name, value: points) in json.entries)
        name: [
          for (final point in points! as List<Object?>)
            if (point case [final String day, final num price])
              PricePoint(DateTime.parse(day), price.toDouble()),
        ],
    });
  }

  /// The columns the app shows, under its names for the fuels. The furnace oils
  /// after them are left out.
  static const _columns = [
    'Petrol 95',
    'Petrol 92',
    'Diesel',
    'Super diesel',
    'Kerosene',
    'Industrial kerosene',
  ];

  /// By fuel, oldest first.
  final Map<String, List<PricePoint>> prices;

  Map<String, Object?> toJson() => {
    for (final MapEntry(key: name, value: points) in prices.entries)
      name: [
        for (final point in points) [isoDay(point.day), point.value],
      ],
  };

  @override
  List<Object?> get props => [prices];
}
