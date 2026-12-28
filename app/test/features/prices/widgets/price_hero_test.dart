import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/graph.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/features/prices/cubit/prices_cubit.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/widgets/price_hero.dart';

void main() {
  final today = DateTime(2026, 12, 28);

  Future<void> pump(
    WidgetTester tester,
    List<PricePoint> points, {
    bool steps = false,
    ValueChanged<GraphRange>? onRange,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: PriceHero(
          price: PriceLine(
            id: 'beans',
            name: 'Beans',
            unit: 'a kilo, Pettah',
            icon: AppIcons.plant,
            points: points,
            steps: steps,
          ),
          range: GraphRange.year,
          today: today,
          onRange: onRange ?? (_) {},
        ),
      ),
    ),
  );

  int daysShown(WidgetTester tester) =>
      tester.widget<PriceGraph>(find.byType(PriceGraph)).days;

  testWidgets('offers only the ranges its prices reach', (tester) async {
    final picked = <GraphRange>[];
    await pump(
      tester,
      [PricePoint(DateTime(2026, 10, 6), 4365)],
      steps: true,
      onRange: picked.add,
    );
    await tester.pumpAndSettle();

    expect(find.text('1M'), findsOneWidget);
    expect(find.text('3M'), findsOneWidget);
    expect(find.text('6M'), findsNothing);
    expect(find.text('1Y'), findsNothing);
    expect(daysShown(tester), GraphRange.quarter.days);

    await tester.tap(find.text('1M'));
    expect(picked, [GraphRange.month]);
  });

  testWidgets('prices of a few days say since when instead', (tester) async {
    await pump(tester, [
      PricePoint(DateTime(2026, 12, 8), 600),
      PricePoint(DateTime(2026, 12, 22), 1100),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('1M'), findsNothing);
    expect(find.text('Since 8 December'), findsOneWidget);
  });
}
