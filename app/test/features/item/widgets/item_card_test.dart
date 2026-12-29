import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/item/widgets/item_card.dart';

import '../../../helpers/fake_branch.dart';

void main() {
  final now = DateTime.now();

  Future<void> show(WidgetTester tester, ItemTile tile) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: tile),
    ),
  );

  FeedItem vacancy({int? closesIn}) => FeedItem.fromJson(
    notice(
      'weekly-2510-a',
      '2026-10-09',
      headline: 'Recruitment to the Post of Marine Engineer - 2026',
      closes: closesIn == null
          ? null
          : isoDay(DateTime(now.year, now.month, now.day + closesIn)),
    ),
  );

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  testWidgets('a row says what it is and who from, and across how long is '
      'left, that it is new, or its date', (tester) async {
    final colors = AppTheme.light.colorScheme;

    await show(tester, ItemTile(item: vacancy(closesIn: 4), isNew: true));
    expect(find.text('Marine Engineer'), findsOneWidget);
    expect(find.text("Registrar General's Department"), findsOneWidget);
    expect(find.text('New'), findsNothing);
    expect(colorOf(tester, '4 days left'), colors.tertiary);

    await show(tester, ItemTile(item: vacancy(closesIn: 20)));
    expect(colorOf(tester, '20 days left'), colors.onSurfaceVariant);

    await show(tester, ItemTile(item: vacancy(), isNew: true));
    expect(colorOf(tester, 'New'), colors.primary);

    await show(tester, ItemTile(item: vacancy(closesIn: -1)));
    expect(
      find.text(cardDate(DateTime(2026, 10, 9), today: now)),
      findsOneWidget,
    );
  });

  testWidgets('where every row has the same date, one that closed says that', (
    tester,
  ) async {
    await show(tester, ItemTile(item: vacancy(closesIn: -1), showDate: false));
    expect(
      colorOf(tester, 'Closed'),
      AppTheme.light.colorScheme.onSurfaceVariant,
    );
    expect(find.textContaining('Oct'), findsNothing);
  });

  testWidgets('a searched word that only the official title has brings its '
      'line', (tester) async {
    Finder official() =>
        find.textContaining('Recruitment to the Post', findRichText: true);

    await show(
      tester,
      ItemTile(item: vacancy(), highlight: const ['marine', 'recruit']),
    );
    expect(official(), findsOneWidget);

    // The row has it, or neither does: "fuel" finds petrol by its other name.
    await show(
      tester,
      ItemTile(item: vacancy(), highlight: const ['marine', 'registrar']),
    );
    expect(official(), findsNothing);
    await show(tester, ItemTile(item: vacancy(), highlight: const ['fuel']));
    expect(official(), findsNothing);
  });
}
