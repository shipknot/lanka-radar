import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/radar.dart';

void main() {
  const blips = [
    Blip(turn: 0.25, distance: 0.4, color: Colors.teal),
    Blip(turn: 0.75, distance: 1, color: Colors.grey),
  ];

  RadarPainter painter(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<RadarPainter>()
      .single;

  Widget app(Widget child, {bool still = false}) => MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Scaffold(body: Center(child: child)),
    ),
  );

  group('a radar to read', () {
    const scope = RadarScope(
      size: 200,
      blips: blips,
      rings: [(0.5, '6 h'), (1, '1 day')],
    );

    testWidgets('finds its blips in one turn, then rests', (tester) async {
      await tester.pumpWidget(app(scope));
      expect(painter(tester).found, 0);

      await tester.pump(Motion.sweep ~/ 4);
      expect(painter(tester).found, inExclusiveRange(0, 1));

      // It would never settle if the sweep went on.
      await tester.pumpAndSettle();
      expect(painter(tester).found, 1);
      expect(painter(tester).still, 1);
      expect(painter(tester).turn, closeTo(RadarScope.rest, 0.001));
    });

    testWidgets("stands still with Android's animations off", (tester) async {
      await tester.pumpWidget(app(scope, still: true));

      expect(painter(tester).found, 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('names its rings on the rings, below the centre', (
      tester,
    ) async {
      await tester.pumpWidget(app(scope));
      await tester.pumpAndSettle();
      final centre = tester.getCenter(find.byType(RadarScope));

      expect(
        tester.getCenter(find.text('6 h')),
        offsetMoreOrLessEquals(centre + const Offset(0, 50), epsilon: 0.6),
      );
      expect(
        tester.getCenter(find.text('1 day')),
        offsetMoreOrLessEquals(centre + const Offset(0, 100), epsilon: 0.6),
      );
    });
  });
}
