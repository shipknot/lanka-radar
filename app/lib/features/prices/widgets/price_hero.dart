import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/graph.dart';
import 'package:lanka_radar/app/viz/rolling_number.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/features/prices/cubit/prices_cubit.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// The price a page is about, large, with how it moved and its graph.
class PriceHero extends StatelessWidget {
  const PriceHero({
    required this.price,
    required this.range,
    required this.today,
    required this.onRange,
    super.key,
  });

  final PriceLine price;

  /// The range picked; the graph shows less when the price is newer.
  final GraphRange range;
  final DateTime today;
  final ValueChanged<GraphRange> onRange;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final share = price.share;
    final ranges = GraphRange.worthwhile(price.span(today));
    final shown = ranges.contains(range) ? range : ranges.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: share == null ? null : () => shareText(context, share),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(pageMargin, 4, pageMargin, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    RoundIcon(price.icon),
                    const SizedBox(width: 11),
                    Expanded(
                      child: NameLine(
                        price.name,
                        detail: price.unit,
                        size: 16.5,
                        detailSize: 14,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: RollingNumber(
                            text: amount(price.price),
                            style: AppText.hero(context),
                            quiet: colors.outline,
                          ),
                        ),
                      ),
                    ),
                    if (price.move case final move?) ...[
                      const SizedBox(width: 12),
                      // Larger, it would leave the number no room.
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: MoveChip(change: move.change, text: move.text),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        PriceGraph(
          points: price.points,
          steps: price.steps,
          days: shown.days,
          today: today,
        ),
        if (ranges.length > 1)
          _Ranges(ranges, shown: shown, onRange: onRange)
        else
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _Ranges.height),
            child: Center(
              child: Text(
                'Since ${longDate(price.points.first.day, today: today)}',
                style: AppText.detail(context),
              ),
            ),
          ),
        const SizedBox(height: 6),
      ],
    );
  }
}

/// How far back the graph looks, the one shown on a round ground.
class _Ranges extends StatelessWidget {
  const _Ranges(this.ranges, {required this.shown, required this.onRange});

  static const height = 46.0;

  final List<GraphRange> ranges;
  final GraphRange shown;
  final ValueChanged<GraphRange> onRange;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final range in ranges)
          Semantics(
            button: true,
            selected: range == shown,
            child: InkWell(
              onTap: () => onRange(range),
              customBorder: const StadiumBorder(),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 62,
                  minHeight: height,
                ),
                child: Center(
                  widthFactor: 1,
                  child: AnimatedContainer(
                    duration: Motion.of(context, Motion.short),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 7,
                    ),
                    decoration: ShapeDecoration(
                      color: colors.surfaceContainerHigh.withValues(
                        alpha: range == shown ? 1 : 0,
                      ),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      range.label,
                      style: AppText.row(context).copyWith(
                        fontSize: 14,
                        color: range == shown
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
