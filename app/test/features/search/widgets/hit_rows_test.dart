import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/search/widgets/hit_rows.dart';

void main() {
  testWidgets('a date says when it is, how far off, and if it is tentative', (
    tester,
  ) async {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day + 3);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DateHitRow(
            holiday: HolidayNow(
              day: day,
              name: 'Vesak Full Moon Poya Day',
              tentative: true,
            ),
            words: const ['poya'],
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Vesak Poya', findRichText: true), findsOneWidget);
    expect(find.text('May change'), findsOneWidget);
    expect(find.text(weekdayDate(day)), findsOneWidget);
    expect(find.text('in 3 days'), findsOneWidget);
  });
}
