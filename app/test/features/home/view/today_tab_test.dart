import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/sharing.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/view/today_tab.dart';
import 'package:lanka_radar/features/home/widgets/number_strip.dart';
import 'package:lanka_radar/features/home/widgets/today_lead.dart';
import 'package:lanka_radar/features/power/widgets/off_bar.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

import '../../../helpers/fake_sharing.dart';

/// Shows the states it is given.
class _Home extends Cubit<HomeState> implements HomeCubit {
  _Home(super.initialState);

  var refreshes = 0;

  void show(HomeState state) => emit(state);

  @override
  Future<void> refresh() async => refreshes++;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _home = Place(id: 'home', name: 'Home');

/// A Monday.
DateTime at(int days, [int hour = 0, int minute = 0]) =>
    DateTime(2026, 12, 28 + days, hour, minute);

FeedItem notice(String id, {int age = 1, int? closesIn}) => FeedItem(
  id: id,
  source: 'gazettes',
  topic: closesIn == null ? 'gazettes' : 'jobs',
  headlineEn: 'Notice $id',
  published: at(-age),
  data: {if (closesIn != null) 'closes': isoDay(at(closesIn))},
);

/// Petrol down by 30 a month ago, diesel up by 5, a dollar and a holiday.
NowData numbers({List<PlaceCuts> places = const []}) => NowData(
  fuel: [
    FuelNow(name: 'Petrol 92', price: 394, since: at(-28), was: 424),
    FuelNow(name: 'Diesel', price: 397, since: at(-56), was: 392),
  ],
  fuelHistories: {
    'Petrol 92': [PricePoint(at(-60), 424), PricePoint(at(-28), 394)],
    'Diesel': [PricePoint(at(-90), 392), PricePoint(at(-56), 397)],
  },
  rateHistory: [PricePoint(at(-7), 333.25), PricePoint(at(0), 333.57)],
  holidays: [HolidayNow(day: at(18), name: 'Tamil Thai Pongal Day')],
  power: places.isEmpty ? null : PowerNow(places: places),
);

void main() {
  late TabSelection tabs;
  late FakeSharing sharing;
  late DateTime clock;

  setUp(() {
    tabs = TabSelection();
    sharing = FakeSharing();
    clock = at(0, 14, 30);
  });

  Future<_Home> open(
    WidgetTester tester,
    HomeState state, {
    Size size = const Size(412, 915),
    double text = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final home = _Home(state);
    addTearDown(home.close);
    await tester.pumpWidget(
      RepositoryProvider<Sharing>.value(
        value: sharing,
        child: BlocProvider<HomeCubit>.value(
          value: home,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: TodayTab(tabs: tabs, now: () => clock),
            ),
          ),
        ),
      ),
    );
    return home;
  }

  /// Lets the tab take what the home shows now.
  Future<void> show(WidgetTester tester, _Home home, HomeState state) {
    home.show(state);
    return tester.pump(Duration.zero);
  }

  /// Lets [minutes] pass, one by one.
  Future<void> pass(WidgetTester tester, int minutes) async {
    for (var minute = 0; minute < minutes; minute++) {
      clock = clock.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
    }
  }

  testWidgets('waits for the feed and the numbers', (tester) async {
    final home = await open(tester, const HomeState());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await show(tester, home, HomeState(items: [notice('a')]));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await show(
      tester,
      home,
      HomeState(items: [notice('a')], nowCard: numbers()),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Notice a'), findsOneWidget);
  });

  testWidgets('without a feed it says so, and can try again', (tester) async {
    final home = await open(
      tester,
      const HomeState(items: [], nowCard: NowData(), refreshing: true),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await show(
      tester,
      home,
      const HomeState(items: [], nowCard: NowData(), failed: true),
    );
    expect(find.text("Couldn't load the feed"), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(home.refreshes, 1);

    await show(tester, home, const HomeState(items: [], nowCard: NowData()));
    expect(find.text('Nothing yet'), findsOneWidget);
  });

  group('the numbers', () {
    testWidgets('say how they moved, and open their place', (tester) async {
      await open(
        tester,
        HomeState(items: [notice('a')], nowCard: numbers()),
        size: const Size(800, 900),
      );

      expect(find.text('394'), findsOneWidget);
      expect(find.text('-30'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);
      expect(find.text('333.57'), findsOneWidget);
      expect(find.text('+0.32'), findsOneWidget);
      expect(find.text('Thai Pongal'), findsOneWidget);
      expect(find.text('15 Jan'), findsOneWidget);
      expect(find.text('in 18 days'), findsOneWidget);

      await tester.tap(find.text('Diesel'));
      expect(tabs.value, HomeTab.prices);
      expect(
        tabs.take(),
        PricesRequest(page: PricePage.fuel, line: PriceBook.fuelId('Diesel')),
      );
      await tester.tap(find.text('Dollar'));
      expect(tabs.take(), const PricesRequest(page: PricePage.dollar));
      await tester.tap(find.text('15 Jan'));
      expect(tabs.value, HomeTab.dates);
      expect(tabs.take(), DatesRequest(DateTime(2027, 1, 15)));
    });

    testWidgets('are read out as one, with which way they went', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        HomeState(items: [notice('a')], nowCard: numbers()),
        size: const Size(800, 900),
      );

      expect(
        tester.getSemantics(find.text('394')),
        isSemantics(label: 'Petrol 92\n394\ndown 30', hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('go two by two with the largest text, whole', (tester) async {
      await open(
        tester,
        HomeState(items: [notice('a')], nowCard: numbers()),
        size: const Size(360, 800),
        text: 2,
      );

      expect(tester.takeException(), isNull);
      Rect number(String text) => tester.getRect(find.text(text));
      expect(number('394').top, number('397').top);
      expect(number('333.57').top, greaterThan(number('394').bottom));
      expect(number('333.57').left, number('394').left);
      expect(number('15 Jan').left, number('397').left);
      for (final text in ['394', '397', '333.57', '15 Jan']) {
        expect(number(text).right, lessThanOrEqualTo(360), reason: text);
      }
    });

    testWidgets('are dashes while they are unknown', (tester) async {
      await open(
        tester,
        HomeState(items: [notice('a')], nowCard: const NowData()),
        size: const Size(800, 900),
      );

      expect(find.text('-'), findsNWidgets(4));
      expect(find.text('Next holiday'), findsOneWidget);
    });
  });

  testWidgets("a cut's bar moves by the minute, the rest stays as it is", (
    tester,
  ) async {
    await open(
      tester,
      HomeState(
        items: [notice('a')],
        nowCard: numbers(
          places: [
            PlaceCuts(
              place: _home,
              outages: [
                Outage(
                  kind: OutageKind.maintenance,
                  customers: 40,
                  shapes: const [],
                  time: at(0, 17),
                  reason: 'Way Leaves',
                ),
              ],
              off: (at: at(0, 9, 5), exact: true),
            ),
          ],
        ),
      ),
    );
    expect(find.text('No power at Home'), findsOneWidget);
    expect(
      find.text('Planned: trees being cut near the lines'),
      findsOneWidget,
    );
    expect(find.text('Off since 09:05'), findsOneWidget);
    expect(find.text('Back by 17:00'), findsOneWidget);
    DateTime bar() => tester.widget<OffBar>(find.byType(OffBar)).now;
    expect(bar(), at(0, 14, 30));
    final strip = tester.widget(find.byType(NumberStrip));

    await pass(tester, 2);

    expect(bar(), at(0, 14, 32));
    expect(tester.widget(find.byType(NumberStrip)), same(strip));

    await tester.longPress(find.text('No power at Home'));
    expect(sharing.shared.single, startsWith('Power cut in the area'));
    await tester.tap(find.text('No power at Home'));
    expect(tabs.value, HomeTab.power);
  });

  testWidgets('load shedding counts down, starts and ends by itself', (
    tester,
  ) async {
    clock = at(0, 18, 57);
    await open(
      tester,
      HomeState(
        items: [notice('a')],
        nowCard: numbers(
          places: [
            PlaceCuts(
              place: _home,
              ahead: [PlannedCut(id: '1', start: at(0, 19), end: at(0, 19, 2))],
            ),
          ],
        ),
      ),
    );
    expect(find.text('Load shedding at Home'), findsOneWidget);
    expect(find.text('19:00 to 19:02'), findsOneWidget);
    expect(find.text('In 3 m'), findsOneWidget);

    await pass(tester, 2);
    expect(find.text('In 1 m'), findsOneWidget);

    await pass(tester, 1);
    expect(find.text('No power at Home'), findsOneWidget);
    expect(find.text('Off since 19:00'), findsOneWidget);
    expect(find.text('Back by 19:02'), findsOneWidget);

    await pass(tester, 2);
    expect(find.text('No power at Home'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(TodayLead),
        matching: find.text('Notice a'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a new price leads with its number, and opens its page', (
    tester,
  ) async {
    await open(
      tester,
      HomeState(
        items: [notice('a')],
        nowCard: NowData(
          fuel: [
            FuelNow(name: 'Petrol 92', price: 394, since: at(0), was: 424),
            FuelNow(name: 'Diesel', price: 382, since: at(0), was: 397),
          ],
          fuelHistories: {
            'Petrol 92': [PricePoint(at(-60), 424), PricePoint(at(0), 394)],
            'Diesel': [PricePoint(at(-60), 397), PricePoint(at(0), 382)],
          },
        ),
      ),
    );

    expect(find.text('Petrol 92 is down Rs 30'), findsOneWidget);
    expect(find.text('Since today'), findsOneWidget);
    expect(find.text('Also changed: Diesel'), findsOneWidget);

    await tester.tap(find.text('394 a litre'));
    expect(tabs.value, HomeTab.prices);
    expect(
      tabs.take(),
      PricesRequest(page: PricePage.fuel, line: PriceBook.fuelId('Petrol 92')),
    );
    await tester.longPress(find.text('394 a litre'));
    expect(sharing.shared.single, startsWith('Petrol 92: Rs 394'));
  });

  testWidgets('what else closes this week is in Notices', (tester) async {
    await open(
      tester,
      HomeState(
        items: [
          for (var day = 1; day <= 5; day++) notice('$day', closesIn: day),
        ],
        nowCard: numbers(),
      ),
    );
    expect(find.text('Apply by tomorrow'), findsOneWidget);
    expect(find.text('Notice 2'), findsOneWidget);
    expect(find.text('Notice 3'), findsNothing);

    await tester.tap(find.text('3 more applications close this week'));
    expect(tabs.value, HomeTab.notices);
    expect(tabs.take(), const NoticesRequest());

    tabs.value = HomeTab.today;
    await tester.tap(find.text('All notices'));
    expect(tabs.value, HomeTab.notices);
    expect(tabs.take(), const NoticesRequest());
  });

  testWidgets('days off lead to Dates', (tester) async {
    await open(
      tester,
      HomeState(
        items: [notice('a')],
        nowCard: NowData(
          holidays: [
            HolidayNow(day: at(3), name: 'Duruthu Full Moon Poya Day'),
          ],
        ),
      ),
    );

    await tester.tap(find.text('Thursday 31 December'));
    expect(tabs.value, HomeTab.dates);
    expect(tabs.take(), DatesRequest(at(3)));
  });

  testWidgets('says when nothing is new', (tester) async {
    final home = await open(
      tester,
      HomeState(items: [notice('a'), notice('b')], nowCard: numbers()),
    );
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('Nothing new'), findsNothing);

    await show(
      tester,
      home,
      HomeState(
        items: [notice('a'), notice('b')],
        nowCard: numbers(),
        newSince: at(0, 9),
      ),
    );
    expect(find.text('Nothing new'), findsOneWidget);

    // Nor is there anything to lead with when only power cuts and holidays are
    // followed.
    await show(
      tester,
      home,
      HomeState(
        items: [notice('a'), notice('b')],
        nowCard: numbers(),
        picked: const {},
      ),
    );
    expect(find.byType(TodayLead), findsNothing);
    expect(find.text('Nothing new'), findsOneWidget);
    expect(find.text('All notices'), findsOneWidget);
  });

  testWidgets('everything fits the smallest screen with the largest text', (
    tester,
  ) async {
    Outage outage(OutageKind kind) => Outage(
      kind: kind,
      customers: 40,
      shapes: const [],
      time: at(0, kind == OutageKind.breakdown ? 12 : 17),
      reason: 'Way Leaves',
    );
    await open(
      tester,
      HomeState(
        items: [
          for (var day = 1; day <= 5; day++) notice('$day', closesIn: day),
          notice('a'),
        ],
        nowCard: numbers(
          places: [
            PlaceCuts(place: _home, outages: [outage(OutageKind.breakdown)]),
            PlaceCuts(
              place: const Place(id: 'work', name: 'Work'),
              outages: [outage(OutageKind.maintenance)],
              ahead: [PlannedCut(id: '1', start: at(1, 9), end: at(1, 10))],
            ),
          ],
        ),
      ),
      size: const Size(360, 640),
      text: 2,
    );

    await tester.scrollUntilVisible(find.text('All notices'), 200);
    expect(tester.takeException(), isNull);
  });
}
