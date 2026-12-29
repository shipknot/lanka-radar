import 'package:flutter/material.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/holidays.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/widgets/price_row.dart';

/// The numbers asked for every day: petrol, diesel, the dollar and the next
/// holiday, side by side, or two by two where large text needs the room. Each
/// opens the page it comes from.
class NumberStrip extends StatelessWidget {
  const NumberStrip({required this.prices, required this.tabs, super.key});

  final PriceBook prices;
  final TabSelection tabs;

  /// What each cell has around it is a part of the page's margin.
  static const _margin = pageMargin - _Number.around;

  @override
  Widget build(BuildContext context) {
    final cells = [
      _fuel('Petrol 92'),
      _fuel('Diesel'),
      _Number.price(
        'Dollar',
        prices.dollar,
        onTap: () => tabs.openPrices(page: PricePage.dollar),
      ),
      _holiday(context),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(_margin, 0, _margin, 10),
      child: MediaQuery.textScalerOf(context).scale(10) > 13
          ? Column(
              children: [
                for (final row in [cells.take(2), cells.skip(2)])
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [for (final cell in row) Expanded(child: cell)],
                  ),
              ],
            )
          : LayoutBuilder(
              builder: (context, room) => FittedBox(
                // On a narrow screen all four get a little smaller, rather
                // than one of them being cut.
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: room.maxWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: cells,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _fuel(String name) {
    final id = PriceBook.fuelId(name);
    return _Number.price(
      name,
      prices.fuel.where((line) => line.id == id).firstOrNull,
      onTap: () => tabs.openPrices(page: PricePage.fuel, line: id),
    );
  }

  Widget _holiday(BuildContext context) {
    final today = prices.today;
    final next = prices.now.holidays
        .where((holiday) => !holiday.day.isBefore(today))
        .firstOrNull;
    return _Number(
      name: next == null ? 'Next holiday' : shortHoliday(next.name),
      value: next == null ? '-' : cardDate(next.day, today: next.day),
      note: next == null ? '' : inDays(next.day, today: today),
      color: Theme.of(context).colorScheme.primary,
      onTap: next == null
          ? () => tabs.value = HomeTab.dates
          : () => tabs.openDates(next.day),
    );
  }
}

/// A small name over its number, and under it how it moved.
class _Number extends StatelessWidget {
  const _Number({
    required this.name,
    required this.value,
    required this.note,
    required this.onTap,
    this.color,
  }) : change = null,
       share = null;

  _Number.price(this.name, PriceLine? line, {required this.onTap})
    : value = line == null ? '-' : amount(line.price),
      note = null,
      color = null,
      change = line?.move?.change,
      share = line?.share;

  static const around = 8.0;

  /// The rare long name of a holiday takes two lines.
  static const _widest = 140.0;

  final String name;
  final String value;

  /// In place of a price's [change].
  final String? note;
  final Color? color;
  final double? change;

  /// What a long press shares.
  final String? share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final share = this.share;
    final change = this.change;
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        onLongPress: share == null ? null : () => shareText(context, share),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: around, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.textScalerOf(context).scale(_widest),
                ),
                child: Text(name, style: AppText.detail(context), maxLines: 2),
              ),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: AppText.value(context).copyWith(fontSize: 18.5),
                ),
              ),
              Text(
                note ?? (change == null ? '' : changeText(change)),
                semanticsLabel: switch (change) {
                  null || 0 => null,
                  > 0 => 'up ${amount(change)}',
                  _ => 'down ${amount(-change)}',
                },
                style: AppText.detail(context).copyWith(
                  color: color ?? moveColor(context, change),
                  fontWeight: FontWeight.w600,
                  fontFeatures: tabular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
