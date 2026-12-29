import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/choice_pills.dart';

void main() {
  testWidgets('a pill tapped is the one picked', (tester) async {
    final semantics = tester.ensureSemantics();
    var picked = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ChoicePills(
              labels: const ['Jobs', 'Exams'],
              selected: picked,
              onSelected: (index) => setState(() => picked = index),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Exams'));
    await tester.pumpAndSettle();

    expect(picked, 1);
    expect(
      tester.getSemantics(find.text('Exams')),
      isSemantics(label: 'Exams', isButton: true, isSelected: true),
    );
    semantics.dispose();
  });

  testWidgets('a dot by a name is said too', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ChoicePills(
            labels: const ['Home', 'Work'],
            selected: 0,
            dots: const {1: 'No power'},
            onSelected: (_) {},
          ),
        ),
      ),
    );

    String said(String name) =>
        tester.getSemantics(find.text(name)).label.replaceAll('\n', ' ');
    expect(said('Home'), 'Home');
    expect(said('Work'), 'No power Work');
    semantics.dispose();
  });

  testWidgets('a pill at the edge comes in when tapped, and brings the next', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Center(
          child: SizedBox(
            width: 220,
            child: ChoicePills(
              labels: const ['For you', 'Jobs', 'Exams', 'Prices'],
              selected: 0,
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byType(ChoicePills));
    expect(tester.getRect(find.text('Exams')).left, greaterThan(row.right));

    await tester.tapAt(
      tester.getRect(find.text('Jobs')).centerLeft + const Offset(2, 0),
    );
    await tester.pumpAndSettle();

    expect(tester.getRect(find.text('Exams')).left, lessThan(row.right));
  });
}
