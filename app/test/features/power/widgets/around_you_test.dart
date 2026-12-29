import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/widgets/around_you.dart';

void main() {
  NearbyCut breakdown(double km, int homes) => NearbyCut(
    Outage(
      kind: OutageKind.breakdown,
      customers: homes,
      shapes: const [],
      time: DateTime(2026, 12, 28, 8, 34),
    ),
    km: km,
    turn: 0.25,
  );
  NearbyCut trees(double km, int homes) => NearbyCut(
    Outage(
      kind: OutageKind.maintenance,
      customers: homes,
      shapes: const [],
      time: DateTime(2026, 12, 28, 17),
      reason: 'Way Leaves',
      id: '$km',
    ),
    km: km,
    turn: 0.875,
  );

  Future<void> show(WidgetTester tester, List<NearbyCut> cuts) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: AroundYou(
                cuts: cuts,
                nothing: 'No cuts within 10 km',
                now: DateTime(2026, 12, 28, 10, 20),
                note: 'checked 10:14',
              ),
            ),
          ),
        ),
      );

  testWidgets('lists planned work and larger breakdowns, the rest in a line', (
    tester,
  ) async {
    await show(tester, [
      breakdown(1.3, 1),
      breakdown(2.3, 24),
      trees(4.1, 211),
      breakdown(7, 9),
    ]);

    expect(find.byType(EntryRow), findsNWidgets(2));
    expect(find.text('Breakdown, 24 homes'), findsOneWidget);
    expect(find.text('2 km east, reported 08:34'), findsOneWidget);
    expect(find.text('Trees being cut, 211 homes'), findsOneWidget);
    expect(find.text('4 km north-west, until 17:00'), findsOneWidget);
    expect(find.text('2 small breakdowns, 10 homes in all'), findsOneWidget);
    expect(find.text('checked 10:14'), findsOneWidget);
  });

  testWidgets('lists five at most', (tester) async {
    await show(tester, [
      for (var km = 1; km <= 7; km++) trees(km.toDouble(), 100),
    ]);

    expect(find.byType(EntryRow), findsNWidgets(5));
    expect(find.text('2 more cuts, 200 homes in all'), findsOneWidget);
  });

  testWidgets('one left out of the list is one', (tester) async {
    await show(tester, [
      for (var km = 1; km <= 6; km++) trees(km.toDouble(), 100),
    ]);

    expect(find.text('1 more cut, 100 homes'), findsOneWidget);
  });

  testWidgets('one small breakdown is only that', (tester) async {
    await show(tester, [breakdown(1.3, 1)]);

    expect(find.byType(EntryRow), findsNothing);
    expect(find.text('1 small breakdown, 1 home'), findsOneWidget);
  });

  testWidgets('without any, says what is known', (tester) async {
    await show(tester, const []);

    expect(find.text('No cuts within 10 km'), findsOneWidget);
  });
}
