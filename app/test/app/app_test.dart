import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lanka_radar/app/app.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/notification_router.dart';
import 'package:lanka_radar/app/viz/rolling_number.dart';
import 'package:lanka_radar/core/alerts/notifier.dart';
import 'package:lanka_radar/core/alerts/weekly_alerts.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/data/harti_bulletin.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/features/alerts/view/alerts_page.dart';
import 'package:lanka_radar/features/home/widgets/cut_tile.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/item/widgets/item_card.dart';
import 'package:lanka_radar/features/notices/view/week_page.dart';
import 'package:lanka_radar/features/power/widgets/osm.dart';
import 'package:lanka_radar/features/power/widgets/place_row.dart';
import 'package:lanka_radar/features/search/view/search_page.dart';

import '../helpers/fake_branch.dart';
import '../helpers/fake_notifier.dart';
import '../helpers/fake_sharing.dart';
import '../helpers/fake_sources.dart';

void main() {
  late AppDatabase database;
  late FakeBranch remote;
  late TabSelection tabs;
  late FakeSharing sharing;
  late Directory pdfFolder;

  setUp(() {
    database = memoryDatabase();
    remote = FakeBranch();
    tabs = TabSelection();
    sharing = FakeSharing();
    pdfFolder = Directory.systemTemp.createTempSync('lanka-radar-pdfs');
  });

  tearDown(() async {
    await database.close();
    pdfFolder.deleteSync(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    NotificationRouter? router,
    DateTime Function()? clock,
    String? switches,
  }) async {
    // As with Android's "Remove animations": Power's rings stay still, so the
    // screens settle.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final feed = FeedRepository(database: database, remote: remote.branch);
    final now = (FakeSources()..switches = switches).repository(
      database,
      now: clock,
    );
    await tester.pumpWidget(
      // Map tiles come from the network, which tests don't reach.
      NoMapTiles(
        child: LankaRadarApp(
          feed: feed,
          now: now,
          alerts: fakeAlerts(database),
          pdfs: PdfStore(
            database: database,
            client: MockClient((request) async => http.Response('', 404)),
            folder: () async => pdfFolder,
          ),
          tabs: router?.tabs ?? tabs,
          sharing: sharing,
          navigatorKey: router?.navigatorKey,
        ),
      ),
    );
    await settle(tester);
  }

  NotificationRouter router() => NotificationRouter(
    FeedRepository(database: database, remote: remote.branch),
    tabs,
  );

  Future<void> showTab(WidgetTester tester, HomeTab tab) async {
    tabs.value = tab;
    await tester.pumpAndSettle();
  }

  /// The number over the graph, which is painted.
  String shownPrice(WidgetTester tester) =>
      tester.widget<RollingNumber>(find.byType(RollingNumber)).text;

  /// Opens a page of Prices by its icon.
  Future<void> openPrices(WidgetTester tester, String page) async {
    await showTab(tester, HomeTab.prices);
    await tester.tap(find.text(page));
    await tester.pumpAndSettle();
  }

  /// The tab's list, not the row of names across its top.
  Finder page() => find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;

  /// A screen tall enough for the whole of Today or Dates.
  void tall(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// A price order with one price and nothing before it.
  Map<String, Object?> tuna() => {
    ...item(
      'gazette-2509-40',
      '2026-10-10',
      topic: 'prices',
      issuer: 'Consumer Affairs Authority',
    ),
    'keyNumbers': [
      {'label': 'Tuna 155g', 'value': 220, 'unit': 'LKR', 'previous': null},
    ],
  };

  testWidgets('Today has the numbers and the latest items, not elections', (
    tester,
  ) async {
    remote.putMonth('2026-10', [
      item('gazette-2510-20', '2026-10-12', group: 'elections'),
      tuna(),
    ]);

    await open(tester);

    expect(find.text('Today'), findsWidgets);
    expect(find.text('Petrol 92'), findsOneWidget);
    expect(find.text('414'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('Tuna 155g fixed at Rs 220'), findsOneWidget);
    expect(find.textContaining('Election'), findsNothing);
  });

  testWidgets('Notices go under month headings, election notices folded', (
    tester,
  ) async {
    remote
      ..putMonth('2026-10', [
        item(
          'gazette-2510-31',
          '2026-10-14',
          group: 'elections',
          headline: 'VACANCY IN ARANAYAKE',
        ),
        item(
          'gazette-2510-30',
          '2026-10-13',
          group: 'elections',
          headline: 'VACANCY IN UDAPALATHA',
        ),
        item(
          'gazette-2510-20',
          '2026-10-12',
          headline: 'FILLING OF A VACANCY IN THE OFFICE OF MEMBER',
        ),
      ])
      ..putMonth('2026-09', [
        item(
          'exam-2479',
          '2026-09-28',
          topic: 'exams',
          headline: 'G.C.E. (O/L) Time Table',
          issuer: 'Department of Examinations',
        ),
      ]);
    await open(tester);

    await showTab(tester, HomeTab.notices);

    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('September 2026'), findsOneWidget);
    expect(
      find.text('Filling of a Vacancy in the Office of Member'),
      findsOneWidget,
    );
    expect(find.text('Election notices'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Vacancy in Aranayake'), findsNothing);

    await tester.tap(find.text('Election notices'));
    await tester.pumpAndSettle();
    expect(find.text('Vacancy in Aranayake'), findsOneWidget);
    expect(find.text('Vacancy in Udapalatha'), findsOneWidget);
  });

  testWidgets('a topic filters the notices', (tester) async {
    remote.putMonth('2026-10', [
      item('gazette-2510-20', '2026-10-12', headline: 'A gazette'),
      item('exam-2479', '2026-10-01', topic: 'exams', headline: 'An exam'),
    ]);
    await open(tester);
    await showTab(tester, HomeTab.notices);

    await tester.tap(find.widgetWithText(Tab, 'Exams'));
    await tester.pumpAndSettle();

    expect(find.text('An exam'), findsOneWidget);
    expect(find.text('A gazette'), findsNothing);
  });

  testWidgets('Dates counts down to the exams, long weekends and holidays', (
    tester,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime inDays(int days) =>
        DateTime(today.year, today.month, today.day + days);
    // A Friday at least a week away, which makes a long weekend.
    final friday = inDays(7 + (DateTime.friday - today.weekday + 7) % 7);
    remote
      ..files['datasets/holidays.json'] = jsonEncode({
        'schema': 1,
        'holidays': [
          {'date': isoDay(friday), 'name': 'A Friday holiday'},
        ],
      })
      ..putMonth('2026-10', [
        {
          ...item(
            'exam-2479',
            '2026-10-12',
            topic: 'exams',
            headline: 'G.C.E. (Ordinary Level) Examination - 2026 Time Table',
          ),
          'data': {
            'kind': 'timetable',
            'days': [isoDay(inDays(30)), isoDay(inDays(31))],
          },
        },
      ]);
    tall(tester);
    await open(tester);
    await showTab(tester, HomeTab.dates);

    expect(find.text('Exams'), findsOneWidget);
    expect(find.text('O/L 2026'), findsOneWidget);
    expect(find.text('in 30 days'), findsOneWidget);
    expect(find.text('Long weekends'), findsOneWidget);
    final sunday = DateTime(friday.year, friday.month, friday.day + 2);
    expect(find.text('3 days, to ${weekdayDate(sunday)}'), findsOneWidget);
    expect(find.text('A Friday holiday'), findsWidgets);
    expect(find.byTooltip('Add to calendar'), findsNWidgets(3));

    await tester.tap(find.byTooltip('Add to calendar').first);
    await tester.pumpAndSettle();
    expect(find.text('No calendar app found'), findsNothing);

    await tester.tap(find.text('O/L 2026'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemPage), findsOneWidget);
  });

  testWidgets('Today puts the power cuts at a place first, and opens Power', (
    tester,
  ) async {
    remote.putMonth('2026-10', [item('gazette-2510-20', '2026-10-12')]);
    await tester.runAsync(
      () => storePowerSetup(FakeSources().repository(database)),
    );
    await open(tester);

    expect(find.text('Power cut at Home'), findsOneWidget);
    expect(find.text('since 09:24'), findsOneWidget);

    await tester.tap(find.text('Power cut at Home'));
    await settle(tester);
    expect(tabs.value, HomeTab.power);
    expect(find.byType(PlaceRow), findsOneWidget);
  });

  testWidgets('a long press shares a notice, a price or a cut as text', (
    tester,
  ) async {
    remote.putMonth('2026-10', [item('gazette-2510-20', '2026-10-12')]);
    await tester.runAsync(
      () => storePowerSetup(FakeSources().repository(database)),
    );
    tall(tester);
    await open(tester);

    // Top to bottom: the cut, a price, then a notice further down.
    await tester.longPress(find.text('Power cut at Home'));
    await tester.longPress(find.text('Petrol 92'));
    await tester.ensureVisible(find.byType(ItemTile).first);
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(ItemTile).first);

    expect(sharing.shared, hasLength(3));
    expect(
      sharing.shared[0],
      startsWith('Power cut in Gampaha (CEB area): a breakdown since 09:24'),
    );
    expect(sharing.shared[1], startsWith('Petrol 92: Rs '));
    expect(
      sharing.shared[2],
      endsWith(
        'Election Commission, 12 Oct 2026\n'
        'https://documents.gov.lk/web/extra_gazettes',
      ),
    );
  });

  testWidgets('cuts to come show on Today and in Dates', (tester) async {
    remote.putMonth('2026-10', [item('gazette-2510-20', '2026-10-12')]);
    await tester.runAsync(
      () => FakeSources()
          .repository(database)
          .savePowerSetup(const PowerSetup(places: [home])),
    );
    tall(tester);
    await open(tester, clock: () => DateTime(2026, 10, 20, 12));

    // One card on Today for the cut to come (the week's line names it too).
    expect(
      find.widgetWithText(CutTile, 'Load shedding at Home'),
      findsOneWidget,
    );

    await showTab(tester, HomeTab.dates);
    expect(find.text('Power cuts ahead'), findsOneWidget);
    // A row each, and the calendar's line when its day is picked.
    expect(find.text('Load shedding at Home'), findsAtLeastNWidgets(2));
    expect(find.text('19:30 to 20:30, group V'), findsOneWidget);
  });

  testWidgets('Power starts with adding a place', (tester) async {
    remote.putMonth('2026-10', [item('gazette-2510-20', '2026-10-12')]);
    await open(tester);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Power'));
    await settle(tester);

    expect(find.text('Watch for power cuts'), findsOneWidget);
    expect(find.text('Add a place'), findsOneWidget);
  });

  testWidgets('the bottom bar switches tabs', (tester) async {
    remote.putMonth('2026-10', [tuna()]);
    await open(tester);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Prices'));
    await tester.pumpAndSettle();
    expect(find.text('Every day'), findsOneWidget);
    expect(shownPrice(tester), '414');

    await tester.tap(find.widgetWithText(NavigationDestination, 'Dates'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Holidays'),
      200,
      scrollable: page(),
    );
    expect(find.text('Holidays'), findsOneWidget);
  });

  testWidgets(
    'each icon of Prices opens its page, and back leads to the front',
    (tester) async {
      remote.putMonth('2026-10', [tuna()]);
      tall(tester);
      await open(tester);
      await showTab(tester, HomeTab.prices);

      for (final (name, heading) in [
        ('Fuel', 'All fuel'),
        ('Dollar', 'Day by day'),
        ('Gas', 'Laugfs'),
        ('Food', 'No prices yet.'),
        ('Wholesale', 'HARTI bulletins'),
        ('Legal max', 'Price orders'),
      ]) {
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, name), findsOneWidget);
        expect(find.text(heading), findsOneWidget, reason: name);
        expect(find.text('Every day'), findsNothing);

        // Android's back.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, 'Prices'), findsOneWidget);
        expect(find.text('Every day'), findsOneWidget);
      }
    },
  );

  testWidgets('with large text the icons of Prices take two rows', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tabs.value = HomeTab.prices;
    await open(tester);

    double top(String page) => tester.getTopLeft(find.text(page)).dy;
    expect(top('Gas'), top('Fuel'));
    expect(top('Food'), greaterThan(top('Fuel')));
    expect(top('Legal max'), top('Food'));
  });

  testWidgets('a row goes on the graph, and Prices tapped again starts over', (
    tester,
  ) async {
    tall(tester);
    await open(tester);
    await openPrices(tester, 'Fuel');
    expect(shownPrice(tester), '414');

    await tester.tap(find.text('Super diesel'));
    await tester.pumpAndSettle();
    expect(shownPrice(tester), '528');
    expect(find.text('Super diesel'), findsNWidgets(2));

    // Another tab and back leaves the page as it was.
    await showTab(tester, HomeTab.dates);
    await showTab(tester, HomeTab.prices);
    expect(shownPrice(tester), '528');

    await tester.tap(find.widgetWithText(NavigationDestination, 'Prices'));
    await tester.pumpAndSettle();
    expect(find.text('Every day'), findsOneWidget);
    expect(shownPrice(tester), '414');
  });

  testWidgets('a tab tapped again goes back to its top', (tester) async {
    remote.putMonth('2026-10', [
      for (var index = 0; index < 30; index++)
        item('exams-$index', '2026-10-12', topic: 'exams'),
    ]);
    await open(tester);
    await showTab(tester, HomeTab.notices);
    final list = tester.state<ScrollableState>(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .hitTestable(),
    );
    list.position.jumpTo(600);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Notices'));
    await tester.pumpAndSettle();

    expect(list.position.pixels, 0);
  });

  testWidgets("Today's numbers open their page of Prices", (tester) async {
    remote.putMonth('2026-10', [item('gazette-2510-20', '2026-10-12')]);
    tall(tester);
    await open(tester);

    await tester.tap(find.text('Diesel'));
    await tester.pumpAndSettle();
    expect(find.text('All fuel'), findsOneWidget);
    expect(shownPrice(tester), '392');

    await showTab(tester, HomeTab.today);
    await tester.tap(find.text('USD/LKR'));
    await tester.pumpAndSettle();
    expect(find.text('Day by day'), findsOneWidget);
  });

  testWidgets('Food has every kind on one page, for the market picked', (
    tester,
  ) async {
    await tester.runAsync(() => storeMarketPrices(database));
    tall(tester);
    await open(tester);
    await openPrices(tester, 'Food');

    for (final name in ['Beans', 'Egg', 'Samba', 'Thalapath']) {
      expect(find.text(name), findsWidgets, reason: name);
    }
    expect(find.text('at Negombo'), findsOneWidget);
    expect(shownPrice(tester), '600');

    await tester.tap(find.text('Pettah'));
    await tester.pumpAndSettle();
    // The good on the graph, at each market.
    expect(find.text('430'), findsOneWidget);
    await tester.tap(find.text('Narahenpita'));
    await settle(tester);

    expect(shownPrice(tester), '700');
    expect(find.text('Pettah'), findsOneWidget);
    expect(
      await FeedRepository(
        database: database,
        remote: remote.branch,
      ).foodMarket(),
      'Narahenpita',
    );
  });

  testWidgets('a paused source shows what it had, saying it is paused', (
    tester,
  ) async {
    await tester.runAsync(() => storeMarketPrices(database));
    tall(tester);
    await open(tester, switches: '{"paused": ["cbsl-market"]}');
    await openPrices(tester, 'Food');

    expect(find.text('Samba'), findsOneWidget);
    expect(find.textContaining('is paused for now'), findsOneWidget);
  });

  testWidgets('Legal max lists the prices in force, each opening its order', (
    tester,
  ) async {
    remote.putMonth('2026-10', [
      tuna(),
      item(
        'gazette-2509-31',
        '2026-10-07',
        topic: 'prices',
        headline: 'An order without a table',
      ),
    ]);
    tall(tester);
    await open(tester);
    await openPrices(tester, 'Legal max');

    expect(find.textContaining('Call 1977'), findsOneWidget);
    expect(find.text('2 gazettes since October'), findsOneWidget);
    await tester.tap(find.text('Tuna, 155 g'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemPage), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Price orders'));
    await tester.pumpAndSettle();
    expect(find.byType(ItemTile), findsNWidgets(2));
  });

  testWidgets('a card opens its item', (tester) async {
    remote.putMonth('2026-10', [
      item('gazette-2510-20', '2026-10-12', headline: 'A gazette'),
    ]);
    tall(tester);
    await open(tester);

    await tester.tap(find.text('A gazette'));
    await tester.pumpAndSettle();

    expect(find.byType(ItemPage), findsOneWidget);
  });

  testWidgets('a tapped notification opens its item', (tester) async {
    remote.putMonth('2026-10', [
      item('gazette-2510-20', '2026-10-12', headline: 'A gazette'),
    ]);
    final notifications = router();
    await open(tester, router: notifications);

    await tester.runAsync(() => notifications.open('other'));
    await tester.runAsync(
      () => notifications.open(itemPayload('gazette-2510-99')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ItemPage), findsNothing);

    await tester.runAsync(
      () => notifications.open(itemPayload('gazette-2510-20')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ItemPage), findsOneWidget);
  });

  testWidgets('fuel and holiday notifications open Prices and Dates', (
    tester,
  ) async {
    remote.putMonth('2026-10', [
      item('gazette-2510-20', '2026-10-12', headline: 'A gazette'),
    ]);
    final notifications = router();
    tall(tester);
    await open(tester, router: notifications);
    await tester.tap(find.text('A gazette'));
    await tester.pumpAndSettle();

    await tester.runAsync(() => notifications.open(fuelPayload));
    await tester.pumpAndSettle();
    expect(find.byType(ItemPage), findsNothing);
    expect(tabs.value, HomeTab.prices);
    expect(find.text('All fuel'), findsOneWidget);

    await tester.runAsync(() => notifications.open(holidaysPayload));
    await tester.pumpAndSettle();
    expect(tabs.value, HomeTab.dates);
    expect(find.text('Holidays'), findsOneWidget);

    await tester.runAsync(() => notifications.open(powerPayload));
    await tester.pumpAndSettle();
    expect(tabs.value, HomeTab.power);
  });

  testWidgets('search finds stored items as you type', (tester) async {
    remote.putMonth('2026-10', [
      item('gazette-2510-20', '2026-10-12', headline: 'Udapalatha vacancy'),
      item('exam-2479', '2026-10-01', topic: 'exams', headline: 'An exam'),
    ]);
    await open(tester);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'udapalatha');
    await settle(tester);
    expect(find.text('Udapalatha vacancy'), findsOneWidget);
    expect(find.text('An exam'), findsNothing);

    await tester.enterText(find.byType(TextField), 'nothing like this');
    await settle(tester);
    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('search finds a gazette by its text, with the line it is in', (
    tester,
  ) async {
    remote
      ..putMonth('2026-10', [
        item('gazette-2510-20', '2026-10-12', headline: 'Customs notification'),
      ])
      ..putTexts('2026-10', {
        'gazette-2510-20':
            'The import of rice from Kilinochchi is exempted from the levy.',
      });
    await open(tester);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'kilinochchi');
    await settle(tester);

    expect(find.text('Customs notification'), findsOneWidget);
    expect(
      find.textContaining(
        'The import of rice from Kilinochchi',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets("a weekly gazette's notification opens its notices", (
    tester,
  ) async {
    remote.putMonth('2026-10', [
      notice('weekly-2510-a', '2026-10-09', headline: 'Post of Registrar'),
      notice(
        'weekly-2510-c',
        '2026-10-09',
        topic: 'exams',
        headline: 'Examination for Excise Guards',
        page: 35,
      ),
    ]);
    final notifications = router();
    await open(tester, router: notifications);

    await tester.runAsync(
      () => notifications.open(weeklyPayload(DateTime(2026, 10, 9))),
    );
    await settle(tester);

    expect(find.byType(WeekPage), findsOneWidget);
    expect(find.text('Gazette of 9 Oct 2026'), findsOneWidget);
    expect(find.text('Vacancies'), findsOneWidget);
    expect(find.text('Examinations'), findsOneWidget);
    expect(find.text('Post of Registrar'), findsOneWidget);
  });

  testWidgets('Dates lists the applications still open', (tester) async {
    remote.putMonth('2026-10', [
      notice(
        'weekly-2510-a',
        '2026-10-09',
        headline: 'Post of Registrar',
        closes: '2099-01-15',
      ),
    ]);
    tall(tester);
    await open(tester);

    await showTab(tester, HomeTab.dates);

    expect(find.text('Applications closing'), findsOneWidget);
    expect(find.text('Post of Registrar'), findsOneWidget);
    // The row leads with its date: the day large over the month.
    expect(find.text('Jan'), findsOneWidget);
  });

  testWidgets("Gas sets Litro's prices beside Laugfs's, in the district "
      'picked', (tester) async {
    remote.putMonth('2026-10', [
      gasList('2026-10-06', {
        'Colombo': [4365, 1750, 815],
        'Jaffna': [4748.84, 1977.13, 999.25],
      }),
    ]);
    tall(tester);
    await open(tester);
    await openPrices(tester, 'Gas');

    // In the bars, and in each company's list.
    expect(find.text('4,365'), findsNWidgets(2));
    expect(find.text('4,965'), findsNWidgets(2));
    expect(find.text('Laugfs costs 600 more'), findsOneWidget);
    expect(find.byType(RollingNumber), findsNothing);

    await tester.tap(find.text('Colombo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Jaffna'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Jaffna'));
    await settle(tester);

    expect(find.text('4,748.84'), findsNWidgets(2));
    expect(find.text('5,336'), findsNWidgets(2));
    expect(
      await FeedRepository(
        database: database,
        remote: remote.branch,
      ).gasDistrict(),
      'Jaffna',
    );
  });

  testWidgets('Wholesale shows the centre picked, the rest at Pettah', (
    tester,
  ) async {
    WholesaleRow beans(double low, double high, {double? kandy}) =>
        WholesaleRow(
          name: 'Beans',
          group: 'Vegetables',
          unit: 'kg',
          prices: {
            'Dambulla': (low: low, high: high),
            if (kandy != null) 'Kandy': (low: kandy, high: kandy + 50),
          },
        );
    const samba = WholesaleRow(
      name: 'Samba 1',
      group: 'Rice',
      unit: 'kg',
      prices: {'Pettah': (low: 225, high: 230)},
    );
    await database.saveFile(
      FileRow(
        path: NowRepository.wholesalePath,
        body: jsonEncode(
          const WholesalePrices()
              .withBulletin(DateTime(2026, 10, 13), [beans(360, 400), samba])
              .withBulletin(DateTime(2026, 10, 20), [
                beans(350, 450, kandy: 400),
                samba,
              ])
              .toJson(),
        ),
        fetchedAt: DateTime(2026, 10, 20),
      ),
    );
    tall(tester);
    await open(tester);
    await openPrices(tester, 'Wholesale');

    // The graph goes by the middle, up from 380 a week before.
    expect(shownPrice(tester), '400');
    expect(find.text('350 to 450 a kilo'), findsOneWidget);
    expect(find.text('20 in a week'), findsOneWidget);
    final beansRow = find
        .ancestor(of: find.text('350-450'), matching: find.byType(InkWell))
        .first;
    expect(
      find.descendant(of: beansRow, matching: find.text('+20')),
      findsOneWidget,
    );
    expect(find.text('at Pettah'), findsOneWidget);
    expect(find.text('225-230'), findsOneWidget);

    await tester.tap(find.text('Dambulla'));
    await tester.pumpAndSettle();
    expect(find.text('400-450'), findsOneWidget, reason: 'beans at Kandy');
    await tester.tap(find.text('Kandy'));
    await settle(tester);

    expect(find.text('400-450'), findsOneWidget);
    expect(find.text('350-450'), findsNothing);
    // One day at Kandy is no line, so rice is on the graph.
    expect(shownPrice(tester), '227.50');
  });

  testWidgets('says so when there is nothing yet', (tester) async {
    await open(tester);

    expect(find.text('Nothing yet'), findsOneWidget);
  });

  testWidgets('offers to try again when the first refresh fails', (
    tester,
  ) async {
    remote.offline = true;

    await open(tester);

    expect(find.text("Couldn't load the feed"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('the menu opens Sources and About', (tester) async {
    await open(tester);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sources'));
    await settle(tester);
    expect(find.text('Read by GitHub'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    expect(find.text('Lanka Radar'), findsOneWidget);
    expect(find.text('Source code'), findsOneWidget);
  });

  testWidgets('the menu opens Alerts', (tester) async {
    await open(tester);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alerts'));
    await settle(tester);

    expect(find.byType(AlertsPage), findsOneWidget);
    expect(find.widgetWithText(SwitchListTile, 'Prices'), findsOneWidget);
  });

  testWidgets('warns in the app bar when the workflow has gone quiet', (
    tester,
  ) async {
    remote.files['status.json'] =
        '{"schema": 1, "checked": "2026-01-01T00:00:00Z", "sources": {}}';

    await open(tester);

    expect(find.byTooltip('A source has gone quiet'), findsOneWidget);
  });
}

/// Lets the database and the fake branch answer, then the screen catch up.
Future<void> settle(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }
}
