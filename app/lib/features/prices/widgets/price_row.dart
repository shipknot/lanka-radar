import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/sparkline.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// A name and its price, with how the price moved under it: tall with an icon
/// and a detail line, or thin for a long list.
class PriceRow extends StatelessWidget {
  const PriceRow({
    required this.name,
    required this.value,
    this.change,
    this.detail,
    this.icon,
    this.line,
    this.share,
    this.onTap,
    this.valueWidth = _priceWidth,
    super.key,
  });

  /// [price]'s row, with its line of the last year, drawn as [drawing] runs.
  factory PriceRow.of(
    PriceLine price, {
    required DateTime today,
    required Animation<double> drawing,
    required VoidCallback? onTap,
    bool tall = false,
  }) => PriceRow(
    name: price.name,
    value: price.range ?? amount(price.price),
    change: price.move?.change,
    detail: price.detail,
    icon: tall ? price.icon : null,
    line: price.drawn
        ? PriceSpark(price, today: today, drawing: drawing)
        : null,
    share: price.share,
    onTap: onTap,
    valueWidth: price.range == null ? _priceWidth : _rangeWidth,
  );

  /// Room for a price, or for a lowest and a highest, so the lines beside them
  /// stay under each other.
  static const _priceWidth = 62.0;
  static const _rangeWidth = 98.0;

  final String name;
  final String value;

  /// Since the price before, or a week before; null when neither is known.
  final double? change;

  /// Under the name in a tall row, beside it in a thin one.
  final String? detail;

  /// Makes it a tall row.
  final TwoTone? icon;
  final Widget? line;

  /// What a long press shares.
  final String? share;
  final VoidCallback? onTap;
  final double valueWidth;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final share = this.share;
    final tall = icon != null;
    final value = AppText.value(context);
    final scaler = MediaQuery.textScalerOf(context);
    // Large text needs the small line's room for the name.
    final line = scaler.scale(16) > 20 ? null : this.line;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        onLongPress: share == null ? null : () => shareText(context, share),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: tall ? 58 : 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: pageMargin,
              vertical: 3,
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  RoundIcon(icon),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: tall
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppText.row(context),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (detail case final detail?)
                              Text(
                                detail,
                                style: AppText.detail(context),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        )
                      : NameLine(name, detail: detail),
                ),
                if (line != null) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: tall ? 62 : 56,
                    height: tall ? 26 : 22,
                    child: line,
                  ),
                ],
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: line == null ? 0 : scaler.scale(valueWidth),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(this.value, style: value, maxLines: 1),
                      if (change case final change?)
                        Text(
                          changeText(change),
                          style: value.copyWith(
                            fontSize: 13,
                            color: moveColor(context, change),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "+15", "-30" or "same".
String changeText(double change) =>
    change == 0 ? 'same' : '${change > 0 ? '+' : '-'}${amount(change.abs())}';

/// A price's last year in a small line, in the colour of its last move.
class PriceSpark extends StatelessWidget {
  const PriceSpark(
    this.price, {
    required this.today,
    required this.drawing,
    super.key,
  });

  final PriceLine price;
  final DateTime today;
  final Animation<double> drawing;

  @override
  Widget build(BuildContext context) => Sparkline(
    points: since(
      price.points,
      DateTime(today.year - 1, today.month, today.day),
    ),
    steps: price.steps,
    until: today,
    color: moveColor(context, price.move?.change),
    stroke: 1.8,
    dot: false,
    drawing: drawing,
  );
}
