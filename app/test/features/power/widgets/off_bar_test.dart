import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/widgets/off_bar.dart';

import '../../../helpers/fake_sources.dart';

void main() {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 12, 28, hour, minute);
  final work = Outage(
    kind: OutageKind.maintenance,
    customers: 438,
    shapes: const [],
    time: at(17),
    reason: 'Way Leaves',
    id: '1',
  );
  final breakdown = Outage(
    kind: OutageKind.breakdown,
    customers: 4,
    shapes: const [],
    time: at(8, 34),
  );

  Future<void> show(
    WidgetTester tester,
    List<Outage> outages, {
    required OffSince off,
    DateTime? now,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: OffBar(
        cuts: PlaceCuts(place: home, outages: outages, off: off),
        now: now ?? at(10, 20),
      ),
    ),
  );

  testWidgets('says since when, and until when', (tester) async {
    await show(tester, [work], off: (at: at(9, 5), exact: true));

    expect(find.text('Off since 09:05'), findsOneWidget);
    expect(find.text('Back by 17:00'), findsOneWidget);
  });

  testWidgets(
    'work already on when the phone first looked was only seen then',
    (tester) async {
      await show(tester, [work], off: (at: at(10, 14), exact: false));

      expect(find.text('First seen 10:14'), findsOneWidget);
    },
  );

  testWidgets('a breakdown has a report time and no promise', (tester) async {
    await show(tester, [breakdown], off: (at: at(8, 34), exact: true));

    expect(find.text('Reported 08:34'), findsOneWidget);
    expect(find.text('No end time yet'), findsOneWidget);
    expect(find.textContaining('Back by'), findsNothing);
  });

  testWidgets('a cut listed past its end is only said to have been due', (
    tester,
  ) async {
    await show(
      tester,
      [work],
      off: (at: at(9, 5), exact: true),
      now: at(17, 30),
    );

    expect(find.text('Was due by 17:00'), findsOneWidget);
  });
}
