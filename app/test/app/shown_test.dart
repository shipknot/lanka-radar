import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/shown.dart';

class _Counter extends Cubit<int> {
  _Counter() : super(0);

  void show(int value) => emit(value);
}

void main() {
  late _Counter cubit;

  /// What each page was built with, in order.
  late List<int> built;

  setUp(() {
    cubit = _Counter();
    built = [];
  });

  tearDown(() => cubit.close());

  Widget counting({BlocBuilderCondition<int>? buildWhen}) =>
      WhileShown<_Counter, int>(
        buildWhen: buildWhen,
        builder: (context, value) {
          built.add(value);
          return Text('$value');
        },
      );

  Widget app(Widget home) => BlocProvider.value(
    value: cubit,
    child: MaterialApp(home: home),
  );

  Future<void> change(WidgetTester tester, int value) async {
    cubit.show(value);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a page is built when its tab is first shown, then kept', (
    tester,
  ) async {
    final pages = [const Text('One'), const TextField(), const Text('Three')];
    Widget at(int index) => app(
      Scaffold(
        body: TabPages(index: index, pages: pages),
      ),
    );

    await tester.pumpWidget(at(0));
    expect(find.text('One'), findsOneWidget);
    expect(find.byType(TextField, skipOffstage: false), findsNothing);

    await tester.pumpWidget(at(1));
    await tester.enterText(find.byType(TextField), 'typed');
    await tester.pumpWidget(at(0));
    expect(find.byType(TextField), findsNothing);
    await tester.pumpWidget(at(1));
    expect(find.text('typed'), findsOneWidget);
    expect(find.text('Three', skipOffstage: false), findsNothing);
  });

  testWidgets('a hidden page waits, and catches up when shown', (tester) async {
    final pages = [counting(), const Text('Other')];
    Widget at(int index) => app(TabPages(index: index, pages: pages));

    await tester.pumpWidget(at(0));
    await change(tester, 1);
    expect(built, [0, 1]);

    await tester.pumpWidget(at(1));
    await change(tester, 2);
    await change(tester, 3);
    expect(built, [0, 1]);

    await tester.pumpWidget(at(0));
    expect(built, [0, 1, 3]);
    expect(find.text('3'), findsOneWidget);

    // Nothing new since: coming back builds nothing.
    await tester.pumpWidget(at(1));
    await tester.pumpWidget(at(0));
    expect(built, [0, 1, 3]);
  });

  testWidgets('a page under another waits too', (tester) async {
    await tester.pumpWidget(app(counting()));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (context) => const Text('Over it')),
      ),
    );
    await tester.pumpAndSettle();
    await change(tester, 1);
    expect(built, [0]);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(built, [0, 1]);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('a change that does not matter builds nothing', (tester) async {
    await tester.pumpWidget(
      app(counting(buildWhen: (before, now) => now.isEven)),
    );
    await change(tester, 1);
    expect(built, [0]);
    await change(tester, 2);
    expect(built, [0, 2]);
  });

  testWidgets('a parent built again builds the page again', (tester) async {
    await tester.pumpWidget(app(counting()));
    await tester.pumpWidget(app(counting()));
    expect(built, [0, 0]);
  });
}
