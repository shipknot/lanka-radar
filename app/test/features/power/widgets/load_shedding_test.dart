import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/widgets/load_shedding.dart';

import '../../../helpers/fake_sources.dart';

void main() {
  final now = DateTime(2026, 10, 20, 14, 30);
  PlannedCut slot(int day, int hour) => PlannedCut(
    id: '$day-$hour',
    start: DateTime(2026, 10, day, hour),
    end: DateTime(2026, 10, day, hour + 1),
  );

  test('has today and tomorrow, with the slot that is on', () {
    final days = LoadShedding.daysOf(
      PlaceCuts(
        place: home,
        outages: [slot(20, 14).asOutage],
        ahead: [slot(20, 19), slot(21, 16), slot(22, 16)],
      ),
      now,
    );

    expect(
      [for (final day in days) (day.day.day, day.slots.length)],
      [(20, 2), (21, 1)],
    );
  });

  test('has nothing for a cut on the map', () {
    final outages = outagesAt(
      parseOutages(fixture('edlcare_outages_49.json')),
      gampahaHome,
    );

    expect(
      LoadShedding.daysOf(PlaceCuts(place: home, outages: outages), now),
      isEmpty,
    );
  });

  testWidgets('says each day with its hours, and the group', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: LoadShedding(
            now: now,
            group: 'V',
            days: LoadShedding.daysOf(
              PlaceCuts(
                place: home,
                ahead: [slot(20, 17), slot(20, 19), slot(21, 16)],
              ),
              now,
            ),
          ),
        ),
      ),
    );

    expect(find.text('group V'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('17:00 to 18:00, 19:00 to 20:00'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('16:00 to 17:00'), findsOneWidget);
  });
}
