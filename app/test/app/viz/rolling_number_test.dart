import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/viz/rolling_number.dart';

void main() {
  Future<void> pump(WidgetTester tester, String text, {bool still = false}) =>
      tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Center(
              child: RollingNumber(
                text: text,
                style: const TextStyle(fontSize: 40),
                quiet: Colors.grey,
              ),
            ),
          ),
        ),
      );

  testWidgets('rolls to a new number, which is what a screen reader hears', (
    tester,
  ) async {
    await pump(tester, '394');
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    final narrow = tester.getSize(find.byType(RollingNumber));

    await pump(tester, '1,094.50');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.bySemanticsLabel('1,094.50'), findsOneWidget);
    expect(
      tester.getSize(find.byType(RollingNumber)).width,
      greaterThan(narrow.width),
    );
    // A number that changes on its way starts from where the digits stand.
    await pump(tester, '397');
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(RollingNumber)), narrow);
  });

  testWidgets("doesn't roll with Android's animations off", (tester) async {
    await pump(tester, '394', still: true);
    await pump(tester, '397', still: true);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
