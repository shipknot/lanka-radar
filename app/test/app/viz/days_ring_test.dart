import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/days_ring.dart';

void main() {
  Future<void> pump(WidgetTester tester, int days, {double text = 1}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(text)),
            child: Center(child: DaysRing(days: days, share: 0.2)),
          ),
        ),
      );

  testWidgets('the ring says how many days are left', (tester) async {
    await pump(tester, 4);
    await tester.pumpAndSettle();
    expect(find.text('4'), findsOneWidget);
    expect(find.text('days'), findsOneWidget);

    await pump(tester, 1);
    expect(find.text('day'), findsOneWidget);
  });

  testWidgets('the last day is called that', (tester) async {
    await pump(tester, 0);
    await tester.pumpAndSettle();
    expect(find.text('Last day'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('its words stay inside with the largest text', (tester) async {
    await pump(tester, 128, text: 2);
    await tester.pumpAndSettle();
    final ring = tester.getRect(find.byType(DaysRing));
    final days = tester.getRect(find.text('days'));
    expect(ring.contains(days.topLeft), isTrue);
    expect(ring.contains(days.bottomRight), isTrue);
  });
}
