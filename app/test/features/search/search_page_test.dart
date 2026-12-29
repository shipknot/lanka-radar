import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/choice_pills.dart';
import 'package:lanka_radar/app/viz/rolling_number.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/prices/view/prices_page.dart';
import 'package:lanka_radar/features/search/view/search_page.dart';
import 'package:lanka_radar/features/search/widgets/hit_rows.dart';

import '../../helpers/fake_branch.dart';
import '../../helpers/fake_home_widget.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_sources.dart';

void main() {
  late AppDatabase database;
  late FakeBranch remote;
  late FeedRepository feed;
  late TabSelection tabs;

  setUp(() {
    database = memoryDatabase();
    remote = FakeBranch()
      ..putMonth('2026-10', [
        item(
          'gazette-2509-31',
          '2026-10-07',
          topic: 'prices',
          headline: 'Revise the Fuel Price',
          issuer: 'Ministry of Energy',
        ),
        item('gazette-2510-20', '2026-10-12', headline: 'Udapalatha vacancy'),
      ]);
    feed = FeedRepository(database: database, remote: remote.branch);
    tabs = TabSelection();
  });

  tearDown(() => database.close());

  Future<void> settle(WidgetTester tester) async {
    for (var round = 0; round < 3; round++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  Future<void> open(WidgetTester tester, {FakeSources? sources}) async {
    final phone = (sources ?? FakeSources()).repository(database);
    await tester.runAsync(() async {
      await feed.refresh();
      await phone.refresh();
    });
    // The graph and the numbers of a price's page would still be drawing.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final home = HomeCubit(
      feed,
      phone,
      fakeAlerts(database),
      FakeHomeScreenWidget(),
    );
    addTearDown(home.close);
    await tester.runAsync(home.reloadNow);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: feed),
          RepositoryProvider.value(value: phone),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () =>
                      Navigator.of(context).push(SearchPage.route(tabs, home)),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Finder heading(String name) => find.widgetWithText(Heading, name);

  Finder pill(String name) =>
      find.descendant(of: find.byType(ChoicePills), matching: find.text(name));

  Finder results() => find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.byType(Scrollable),
  );

  testWidgets('offers common searches before typing', (tester) async {
    await open(tester);

    expect(find.widgetWithText(ActionChip, 'Petrol 92'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Poya'), findsOneWidget);
  });

  testWidgets('groups what it finds, and shows one group alone', (
    tester,
  ) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'fuel');
    await settle(tester);

    expect(heading('Prices'), findsOneWidget);
    expect(heading('Notices'), findsOneWidget);
    expect(heading('Dates'), findsNothing);
    expect(find.text('Diesel', findRichText: true), findsOneWidget);

    await tester.tap(pill('Notices'));
    await settle(tester);
    expect(heading('Prices'), findsNothing);
    expect(heading('Notices'), findsOneWidget);

    await tester.tap(pill('All'));
    await settle(tester);
    expect(heading('Prices'), findsOneWidget);
  });

  testWidgets('a group left without results gives way to the others', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'fuel');
    await settle(tester);
    await tester.tap(pill('Notices'));
    await settle(tester);

    await tester.enterText(find.byType(TextField), 'kerosene');
    await settle(tester);

    expect(heading('Prices'), findsOneWidget);
    expect(find.text('Kerosene', findRichText: true), findsOneWidget);
  });

  testWidgets('a long group shows its first few, and all of it on request', (
    tester,
  ) async {
    remote.putMonth('2026-10', [
      item(
        'gazette-2509-31',
        '2026-10-07',
        topic: 'prices',
        headline: 'Revise the Fuel Price',
        issuer: 'Ministry of Energy',
      ),
      for (var day = 10; day < 22; day++)
        item('gazette-2510-$day', '2026-10-$day', headline: 'Fuel notice $day'),
    ]);
    await open(tester);
    await tester.enterText(find.byType(TextField), 'fuel');
    await settle(tester);

    final last = find.text('Fuel notice 10', findRichText: true);
    await tester.scrollUntilVisible(
      find.text('Show all 13'),
      200,
      scrollable: results(),
    );
    expect(find.text('Fuel notice 21', findRichText: true), findsOneWidget);
    expect(last, findsNothing);

    await tester.tap(find.text('Show all 13'));
    await settle(tester);
    expect(heading('Prices'), findsNothing);
    await tester.scrollUntilVisible(last, 200, scrollable: results());
    expect(last, findsOneWidget);
  });

  testWidgets('a price has its value and how it moved', (tester) async {
    await open(
      tester,
      sources: FakeSources()
        ..ceypetcoPast = fixture('ceypetco_past_prices.json'),
    );

    await tester.enterText(find.byType(TextField), 'petrol 92');
    await settle(tester);

    final row = find.ancestor(
      of: find.text('Petrol 92', findRichText: true),
      matching: find.byType(PriceHitRow),
    );
    expect(
      find.descendant(of: row, matching: find.text('414')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('+15', findRichText: true)),
      findsOneWidget,
    );
  });

  testWidgets('says so when nothing matches', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'zebra');
    await settle(tester);

    expect(find.text('No matches'), findsOneWidget);
    expect(find.byType(ChoicePills), findsNothing);
  });

  testWidgets('a price opens its page of Prices with it on the graph, and back '
      'returns to the results', (tester) async {
    await open(tester);

    await tester.tap(find.widgetWithText(ActionChip, 'Diesel'));
    await settle(tester);
    await tester.tap(find.textContaining('CEYPETCO').first);
    await settle(tester);

    expect(find.byType(PricesPage), findsOneWidget);
    expect(find.text('All fuel'), findsOneWidget);
    expect(
      tester.widget<RollingNumber>(find.byType(RollingNumber)).text,
      '392',
    );

    await tester.pageBack();
    await settle(tester);
    expect(find.byType(PricesPage), findsNothing);
    expect(find.textContaining('CEYPETCO'), findsWidgets);
  });

  testWidgets('remembers a search and forgets it on request', (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), 'udapalatha');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    await tester.tap(find.byTooltip('Clear'));
    await settle(tester);

    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('udapalatha'), findsOneWidget);

    await tester.tap(find.byTooltip('Forget'));
    await settle(tester);
    expect(find.text('Recent'), findsNothing);
  });
}
