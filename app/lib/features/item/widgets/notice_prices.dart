import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/format/labels.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';
import 'package:lanka_radar/features/prices/widgets/price_row.dart';

/// The prices a notice sets, each with the one before it and the change.
class NoticePrices extends StatelessWidget {
  const NoticePrices({required this.item, super.key});

  final FeedItem item;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?_heading(),
        for (final number in item.keyNumbers) _row(number),
      ],
    ),
  );

  Widget? _heading() => switch (TopicLook.of(item)) {
    TopicLook.fuel => const Heading('New prices', note: 'a litre'),
    TopicLook.prices => const Heading('Highest prices allowed'),
    TopicLook.gas => Heading(switch (item.data['district']) {
      final String district => district,
      _ => defaultGasDistrict,
    }, note: 'a cylinder'),
    _ => null,
  };

  static Widget _row(KeyNumber number) {
    final KeyNumber(:label, :value, :previous) = number;
    final (:name, :upTo) = orderedGood(shortLabel(label));
    final was = previous == null || previous == value
        ? null
        : 'was ${amount(previous)}';
    return PriceRow(
      name: name,
      detail: upTo ?? was,
      value: amount(value),
      change: previous == null ? null : value - previous,
    );
  }
}

/// A gas list's prices for the usual cylinder in every district, those that
/// moved with the change when only some did.
class DistrictPrices extends StatelessWidget {
  const DistrictPrices({required this.table, super.key});

  final GasTable table;

  @override
  Widget build(BuildContext context) {
    final prices = {
      for (final district in table.prices.keys)
        district: ?table.at(district)?.prices.firstOrNull,
    };
    if (prices.isEmpty) {
      return const SizedBox.shrink();
    }
    final some = prices.values.any((it) => it.before == it.price);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading('${prices.values.first.size} by district'),
        for (final MapEntry(key: district, value: GasPrice(:price, :before))
            in prices.entries)
          PriceRow(
            name: district,
            value: amount(price),
            change: some && before != null && before != price
                ? price - before
                : null,
          ),
      ],
    );
  }
}
