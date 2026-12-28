import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/graph.dart';
import 'package:lanka_radar/core/data/price_history.dart';

void main() {
  final today = DateTime(2026, 12, 28);
  final petrol = [
    PricePoint(DateTime(2026, 8, 31), 399),
    PricePoint(DateTime(2026, 11, 2), 424),
    PricePoint(DateTime(2026, 11, 30), 394),
  ];

  group('the shape', () {
    test('steps hold their price until the next, and until today', () {
      final shape = GraphShape(petrol, days: 366, today: today, steps: true);

      expect((shape.low, shape.high, shape.end), (394, 424, today));
      expect(shape.levels, hasLength(GraphShape.samples));
      expect(shape.levels.first, closeTo(5 / 30, 0.001));
      expect(shape.levels.last, 0);
      expect(shape.levels.toSet(), hasLength(3));
      expect(shape.highest, petrol[1]);
      expect(shape.lowest, petrol[2]);
    });

    test('a shorter time starts with the price in force then', () {
      final month = GraphShape(petrol, days: 31, today: today, steps: true);

      expect(month.points, [
        PricePoint(DateTime(2026, 11, 27), 424),
        petrol[2],
      ]);
    });

    test('a daily price runs in a line and ends on its last day', () {
      final shape = GraphShape(
        [
          PricePoint(DateTime(2026, 12, 12), 100),
          PricePoint(DateTime(2026, 12, 22), 200),
        ],
        days: 31,
        today: today,
      );

      expect(shape.end, DateTime(2026, 12, 22));
      expect(shape.levels[120], closeTo(0.5, 0.01));
    });

    test('a price that never moved sits in the middle', () {
      final shape = GraphShape(
        [PricePoint(DateTime(2026, 12), 285)],
        days: 366,
        today: today,
        steps: true,
      );

      expect(shape.flat, isTrue);
      expect(shape.levels, everyElement(0.5));
      expect(shape.lone, isFalse);
    });

    test('reads the price in force on a day, or the nearest day with one', () {
      final steps = GraphShape(petrol, days: 366, today: today, steps: true);
      expect(steps.at(0), petrol.first);
      expect(steps.at(0.6).value, 424);
      expect(steps.at(2), PricePoint(today, 394));

      final line = GraphShape(
        [
          PricePoint(DateTime(2026, 12, 12), 100),
          PricePoint(DateTime(2026, 12, 14), 120),
          PricePoint(DateTime(2026, 12, 22), 200),
        ],
        days: 31,
        today: today,
      );
      expect(line.at(0.3).value, 120);
      expect(line.at(0.9).value, 200);
    });
  });

  group('the graph', () {
    final ticks = <Object?>[];

    setUp(ticks.clear);

    Future<void> pump(
      WidgetTester tester, {
      List<PricePoint>? points,
      bool still = false,
    }) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            ticks.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Scaffold(
              body: ListView(
                children: [
                  PriceGraph(
                    points: points ?? petrol,
                    days: 366,
                    today: today,
                    steps: true,
                  ),
                  const SizedBox(height: 2000),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('says its highest and lowest to a screen reader', (
      tester,
    ) async {
      await pump(tester);
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('Highest 424 on 2 Nov, lowest 394 on 30 Nov'),
        findsOneWidget,
      );
    });

    testWidgets('a finger sliding across feels each price it passes', (
      tester,
    ) async {
      await pump(tester);
      await tester.pumpAndSettle();

      final graph = tester.getRect(find.byType(PriceGraph));
      final finger = await tester.startGesture(graph.centerLeft);
      for (var step = 1; step <= 20; step++) {
        await finger.moveTo(
          graph.centerLeft + Offset(graph.width * step / 20, 0),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();

      expect(ticks, hasLength(2));
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        0,
      );
    });

    testWidgets('the page scrolls under a finger moving up it', (tester) async {
      await pump(tester);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(PriceGraph), const Offset(0, -120));
      await tester.pumpAndSettle();

      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(90),
      );
      expect(ticks, isEmpty);
    });

    testWidgets('glides into another price', (tester) async {
      await pump(tester);
      await tester.pumpAndSettle();
      await pump(
        tester,
        points: [
          PricePoint(DateTime(2026, 10), 392),
          PricePoint(DateTime(2026, 11, 2), 397),
        ],
      );
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Highest 397 on 2 Nov, lowest 392 on 1 Oct'),
        findsOneWidget,
      );
    });

    testWidgets("is there at once with Android's animations off", (
      tester,
    ) async {
      await pump(tester, still: true);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
