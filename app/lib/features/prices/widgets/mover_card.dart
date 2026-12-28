import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/press.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/widgets/price_row.dart';

/// The foods whose prices moved most in a week, as a row of cards that
/// scrolls sideways.
class Movers extends StatelessWidget {
  const Movers({
    required this.prices,
    required this.today,
    required this.drawing,
    required this.onShow,
    super.key,
  });

  final List<PriceLine> prices;
  final DateTime today;
  final Animation<double> Function(int index) drawing;
  final ValueChanged<PriceLine> onShow;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(pageMargin, 4, pageMargin, 10),
    child: Row(
      spacing: 9,
      children: [
        for (final (index, price) in prices.indexed)
          _MoverCard(
            price: price,
            line: PriceSpark(price, today: today, drawing: drawing(index)),
            onTap: () => onShow(price),
          ),
      ],
    ),
  );
}

class _MoverCard extends StatelessWidget {
  const _MoverCard({
    required this.price,
    required this.line,
    required this.onTap,
  });

  final PriceLine price;
  final Widget line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = AppText.value(context);
    final percent = price.move!.percent!;
    final share = price.share;
    return Press(
      child: MergeSemantics(
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: share == null ? null : () => shareText(context, share),
            child: Container(
              constraints: const BoxConstraints(minWidth: 114),
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
              child: IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      price.name,
                      style: AppText.row(context).copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(height: 26, child: line),
                    const SizedBox(height: 7),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      spacing: 10,
                      children: [
                        Text(
                          amount(price.price),
                          style: value.copyWith(fontSize: 16),
                        ),
                        Text(
                          percentText(percent),
                          style: value.copyWith(
                            fontSize: 13,
                            color: moveColor(context, percent),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "+43%", or "-2.5%" for a small one.
String percentText(double percent) {
  final size = percent.abs();
  final text = size < 10 ? size.toStringAsFixed(1) : '${size.round()}';
  return '${percent < 0 ? '-' : '+'}${text.replaceFirst('.0', '')}%';
}
