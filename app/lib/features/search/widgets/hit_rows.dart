import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/holidays.dart';
import 'package:lanka_radar/core/format/labels.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/features/item/widgets/highlight.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/widgets/price_row.dart';
import 'package:lanka_radar/features/search/search_results.dart';

/// A price search found: what it is, where and when, and how it moved.
class PriceHitRow extends StatelessWidget {
  const PriceHitRow({
    required this.hit,
    required this.words,
    required this.onTap,
    super.key,
  });

  final PriceHit hit;
  final List<String> words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    String date(DateTime day) => cardDate(day, today: today);
    final (icon, name, where, value) = switch (hit) {
      FuelHit(:final fuel) => (
        PriceBook.fuelIcon(fuel.name),
        fuel.name,
        'CEYPETCO, since ${date(fuel.since)}',
        amount(fuel.price),
      ),
      RateHit(:final rate) => (
        AppIcons.dollar,
        'US dollar',
        'Central Bank, ${date(rate.day)}',
        amount(rate.rate),
      ),
      GasHit(price: final price?) => (
        price.icon,
        price.name,
        price.detail,
        amount(price.price),
      ),
      GasHit(:final list) => (
        AppIcons.gas,
        'Litro price list',
        'from ${date(list.effective ?? list.published)}',
        null,
      ),
      OrderPriceHit(:final order, :final number) => (
        AppIcons.gavel,
        _good(number.label),
        [?order.issuer, date(order.published)].join(', '),
        amount(number.value),
      ),
      MarketHit(:final quote, :final day) => (
        PriceBook.foodIcon(quote.good.name, quote.good.section),
        foodName(quote.good.name),
        '${quote.good.aUnit}, ${quote.market}, ${date(day)}',
        amount(quote.price),
      ),
      WholesaleHit(:final quote) => (
        PriceBook.foodIcon(quote.good.name, quote.good.group),
        quote.good.name,
        '${quote.good.aUnit}, ${quote.market} wholesale, '
            '${date(quote.now.day)}',
        rangeText(quote.now.low, quote.now.high),
      ),
    };
    return EntryRow(
      icon: icon,
      title: name,
      span: _found(context, name, words),
      detail: where,
      end: value == null
          ? Icon(
              AppIcons.next,
              size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            )
          : _Value(value, change: hit.change),
      onTap: onTap,
    );
  }

  static String _good(String label) {
    final (:name, :upTo) = orderedGood(shortLabel(label));
    return upTo == null ? name : '$name $upTo';
  }
}

/// A price with its move under it, or beside it where the row puts both under
/// the words.
class _Value extends StatelessWidget {
  const _Value(this.value, {required this.change});

  final String value;
  final double? change;

  @override
  Widget build(BuildContext context) {
    final style = AppText.value(context);
    final moved = switch (change) {
      null => null,
      final change => TextSpan(
        text: changeText(change),
        style: style.copyWith(fontSize: 13, color: moveColor(context, change)),
      ),
    };
    if (EntryRow.endsUnder(context)) {
      return Text.rich(
        TextSpan(
          text: value,
          children: [
            if (moved != null) ...[const TextSpan(text: '  '), moved],
          ],
        ),
        style: style,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(value, style: style),
        if (moved != null) Text.rich(moved),
      ],
    );
  }
}

/// A holiday search found, with its day and how far off it is.
class DateHitRow extends StatelessWidget {
  const DateHitRow({
    required this.holiday,
    required this.words,
    required this.onTap,
    super.key,
  });

  final HolidayNow holiday;
  final List<String> words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final HolidayNow(:day, :name, :tentative, :tamil) = holiday;
    final title = shortHoliday(name);
    final date = weekdayDate(day);
    final off = inDays(day, today: DateTime.now());
    return EntryRow(
      icon: holidayIcon(name),
      title: title,
      span: _found(context, title, words),
      detail: tentative ? 'May change' : null,
      below: tamil == null
          ? null
          : Text.rich(
              _found(context, tamil, words),
              style: AppText.detail(context),
            ),
      end: EntryRow.endsUnder(context)
          ? EndText('$date, $off')
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  date,
                  style: AppText.row(context).copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 1),
                EndText(off),
              ],
            ),
      onTap: onTap,
    );
  }
}

/// [text] with the words looked for picked out, as in a notice's title.
TextSpan _found(BuildContext context, String text, List<String> words) =>
    highlighted(
      text,
      words,
      strong: TextStyle(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
    );
