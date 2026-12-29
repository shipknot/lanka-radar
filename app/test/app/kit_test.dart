import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/icons.dart';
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

  testWidgets("a row's end goes under its words with large text", (
    tester,
  ) async {
    Widget row(double scale) => MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: const EntryRow(
        icon: AppIcons.jobs,
        title: 'Engineer',
        detail: 'Fisheries',
        end: EndText('4 days'),
        mark: Icon(AppIcons.down),
      ),
    );
    await pump(tester, row(1));
    final title = tester.getRect(find.text('Engineer'));
    expect(tester.getRect(find.text('4 days')).left, greaterThan(title.right));

    await pump(tester, row(2));
    final detail = tester.getRect(find.text('Fisheries'));
    final end = tester.getRect(find.text('4 days'));
    expect(end.left, detail.left);
    expect(end.top, greaterThanOrEqualTo(detail.bottom));
    // An icon has its room either way.
    final mark = tester.getRect(find.byIcon(AppIcons.down));
    expect(mark.left, greaterThan(detail.right));
  });

  testWidgets('the mark of a row that opens something stays at its end with '
      'large text', (tester) async {
    await pump(
      tester,
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: OpenRow(
          icon: AppIcons.privacy,
          name: 'Privacy policy',
          mark: AppIcons.leave,
          onTap: () {},
        ),
      ),
    );

    expect(
      tester.getRect(find.byIcon(AppIcons.leave)).left,
      greaterThan(tester.getRect(find.text('Privacy policy')).right),
    );
  });
}
