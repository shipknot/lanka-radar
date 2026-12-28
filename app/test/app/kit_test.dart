import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {double width = 400}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      );

  testWidgets('a detail stands beside its name, or under it without room', (
    tester,
  ) async {
    const line = NameLine('Petrol 92', detail: 'a litre');
    await pump(tester, line);
    final name = tester.getRect(find.text('Petrol 92'));
    expect(tester.getRect(find.text('a litre')).left, greaterThan(name.right));

    await pump(tester, line, width: 200);
    final under = tester.getRect(find.text('a litre'));
    expect(under.left, name.left);
    expect(under.top, greaterThanOrEqualTo(name.bottom));
  });
}
