import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/format/numbers.dart';

/// What the same cylinder costs from each company: a bar each, the longer the
/// dearer, and the difference in words.
class GasBars extends StatelessWidget {
  const GasBars({
    required this.size,
    required this.litro,
    required this.laugfs,
    required this.drawing,
    super.key,
  });

  /// "12.5 kg".
  final String size;
  final double litro;
  final double laugfs;

  /// The bars grow as it runs from 0 to 1.
  final Animation<double> drawing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dearest = math.max(litro, laugfs);
    final more = (litro - laugfs).abs();
    final text = AppText.row(context).copyWith(fontSize: 14.5);
    final scaler = MediaQuery.textScalerOf(context);
    Widget bar(String name, double price, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: scaler.scale(52)),
            child: Text(
              name,
              style: text.copyWith(fontWeight: FontWeight.w400),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedBuilder(
              animation: drawing,
              builder: (context, _) => FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor:
                    price / dearest * Motion.enter.transform(drawing.value),
                child: Container(
                  height: 12,
                  decoration: ShapeDecoration(
                    color: color,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: scaler.scale(60)),
            child: Text(
              amount(price),
              style: AppText.value(context),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$size cylinder', style: text),
          const SizedBox(height: 4),
          bar('Litro', litro, colors.primary),
          bar('Laugfs', laugfs, colors.outline),
          const SizedBox(height: 4),
          Text(
            more == 0
                ? 'Both cost the same'
                : '${litro > laugfs ? 'Litro' : 'Laugfs'} costs '
                      '${amount(more)} more',
            style: AppText.detail(context).copyWith(fontSize: 14.5),
          ),
        ],
      ),
    );
  }
}
