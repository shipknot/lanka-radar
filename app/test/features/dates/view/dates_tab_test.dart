import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/calendar.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/sharing.dart';
import 'package:lanka_radar/features/dates/cubit/dates_cubit.dart';
import 'package:lanka_radar/features/dates/view/dates_tab.dart';
import 'package:lanka_radar/features/dates/view/month_page.dart';
import 'package:lanka_radar/features/dates/view/year_page.dart';
import 'package:lanka_radar/features/dates/widgets/date_row.dart';
import 'package:lanka_radar/features/dates/widgets/growth.dart';
import 'package:lanka_radar/features/dates/widgets/month_pager.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';

import '../../../helpers/fake_sharing.dart';
import '../../../helpers/fake_sources.dart' show home;
import '../../../helpers/sample_dates.dart';

/// Shows the state a test gives it.
class _FakeHome extends Cubit<HomeState> implements HomeCubit {
  _FakeHome(super.initialState);

  int refreshes = 0;

  void show(HomeState state) => emit(state);

  @override
  Future<void> refresh() async => refreshes++;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

HomeState _state({
  List<HolidayNow>? holidays,
  List<FeedItem> items = const [],
  PowerNow? power,
}) => HomeState(
  items: items,
  nowCard: NowData(allHolidays: holidays ?? sampleHolidays, power: power),
);

void main() {
  late DatesCubit dates;
  late _FakeHome homeCubit;
  late FakeSharing sharing;
  late List<CalendarEvent> added;
  late bool hasCalendar;
  late DateTime now;

  /// Whether Dates is the tab on screen.
  late ValueNotifier<bool> shown;

  setUp(() {
    dates = DatesCubit();
    sharing = FakeSharing();
    added = [];
    hasCalendar = true;
    now = DateTime(2026, 12, 28, 11, 33);
    shown = ValueNotifier(true);
  });

  /// Opens the tab in what the bars of a common phone leave of its screen.
  Future<void> open(
    WidgetTester tester, {
    HomeState? state,
    Size size = const Size(412, 743),
    double text = 1,
    bool animations = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: !animations,
      );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    homeCubit = _FakeHome(state ?? _state());
    addTearDown(homeCubit.close);
    addTearDown(dates.close);
    await tester.pumpWidget(
      RepositoryProvider<Sharing>.value(
        value: sharing,
        child: MultiBlocProvider(
          providers: [
            BlocProvider<HomeCubit>.value(value: homeCubit),
            BlocProvider.value(value: dates),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: ValueListenableBuilder(
                valueListenable: shown,
                builder: (context, shown, tab) =>
                    TickerMode(enabled: shown, child: tab!),
                child: DatesTab(
                  clock: () => now,
                  addToCalendar: (event) async {
                    added.add(event);
                    return hasCalendar;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder monthNamed(String name) => find.widgetWithText(SmallMonth, name);

  Future<void> openMonth(WidgetTester tester, String name) async {
    await tester.tap(monthNamed(name));
    await tester.pumpAndSettle();
  }

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// The month open, by its name and year.
  void expectMonth(String name, int year) {
    final page = find.byType(MonthPage);
    expect(
      find.descendant(of: page, matching: find.text(name)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: page, matching: find.text('$year')),
      findsOneWidget,
    );
  }

  /// Of the page itself, not the months in it, which scroll sideways.
  ScrollPosition page(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  group('the year', () {
    testWidgets('stands under the next holiday, with what is in it', (
      tester,
    ) async {
      await open(tester);

      expect(find.text('Thai Pongal'), findsOneWidget);
      expect(find.text('Friday 15 January, 3 days off'), findsOneWidget);
      expect(find.text('18'), findsOneWidget);
      expect(find.text('2027'), findsOneWidget);
      expect(find.text('25 holidays, 9 long weekends'), findsOneWidget);
      expect(find.byType(SmallMonth), findsNWidgets(12));
      expect(find.text('Holiday'), findsOneWidget);
      expect(find.text('Long weekend'), findsOneWidget);
    });

    testWidgets('is on one screen, whichever it is', (tester) async {
      // Few words, as the font of tests is far wider than the app's.
      await open(
        tester,
        state: _state(
          holidays: [
            holiday('2026-07-29', 'Esala Full Moon Poya Day'),
            holiday('2027-05-01', 'May Day'),
          ],
        ),
      );
      expect(find.byType(SmallMonth), findsNWidgets(12));
      expect(page(tester).maxScrollExtent, 0);

      // It takes a week more than 2027.
      await tapAt(tester, find.byTooltip('2026'));
      expect(page(tester).maxScrollExtent, 0);
    });

    testWidgets('has six months across on a phone on its side', (tester) async {
      await open(tester, size: const Size(915, 300));

      expect(
        tester.getTopLeft(monthNamed('Jun')).dy,
        tester.getTopLeft(monthNamed('Jan')).dy,
      );
      expect(
        tester.getTopLeft(monthNamed('Jul')).dx,
        tester.getTopLeft(monthNamed('Jan')).dx,
      );
    });

    testWidgets('says when the next holiday is tomorrow, and today once it is '
        'midnight', (tester) async {
      now = DateTime(2027, 1, 14, 23, 59);
      await open(tester);
      expect(find.text('Tomorrow'), findsOneWidget);

      now = DateTime(2027, 1, 15);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('has a button for each month that says what is in it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(tester);

      expect(
        tester.getSemantics(monthNamed('Jan')),
        isSemantics(
          label: 'January, 2 holidays, 2 long weekends',
          isButton: true,
          hasTapAction: true,
        ),
      );
      expect(tester.getSemantics(monthNamed('Jul')).label, 'July, 1 holiday');
      semantics.dispose();
    });

    testWidgets('has an arrow, and a flick, to the other one known', (
      tester,
    ) async {
      await open(tester);
      expect(find.byTooltip('2028'), findsNothing);

      await tapAt(tester, find.byTooltip('2026'));
      expect(find.text('4 holidays, 1 long weekend'), findsOneWidget);
      expect(find.byTooltip('2025'), findsNothing);

      await tester.fling(monthNamed('Jun'), const Offset(-200, 0), 1200);
      await tester.pumpAndSettle();
      expect(find.text('25 holidays, 9 long weekends'), findsOneWidget);
      // There is nothing after it.
      await tester.fling(monthNamed('Jun'), const Offset(-200, 0), 1200);
      await tester.pumpAndSettle();
      expect(find.text('2027'), findsOneWidget);
    });

    testWidgets('waits for the data, and says so when it has no holidays', (
      tester,
    ) async {
      await open(tester, state: _state(holidays: const []));

      expect(find.text('2026'), findsOneWidget);
      expect(find.text('No holidays yet'), findsOneWidget);

      homeCubit.show(_state());
      await tester.pumpAndSettle();
      expect(find.text('25 holidays, 9 long weekends'), findsOneWidget);
    });

    testWidgets('refreshes when it is pulled down', (tester) async {
      await open(tester);

      await tester.fling(monthNamed('Jun'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(homeCubit.refreshes, 1);
    });
  });

  group('a month', () {
    testWidgets('opens from the year with all there is in it as rows', (
      tester,
    ) async {
      await open(tester);
      await openMonth(tester, 'May');

      expectMonth('May', 2027);
      expect(find.byType(YearPage), findsNothing);
      expect(find.byType(DateRow), findsNWidgets(4));
      expect(find.text('May Day'), findsOneWidget);
      expect(find.text('Saturday 1'), findsOneWidget);
      expect(find.text('124 days'), findsOneWidget);
      expect(find.text('Monday 17, 3 days off, may change'), findsOneWidget);
      expect(
        find.text('Wednesday 19. Take Tuesday off for 6 days'),
        findsOneWidget,
      );
      // Only the marks it has.
      expect(find.text('Long weekend'), findsOneWidget);
      expect(find.text('Exam'), findsNothing);
    });

    testWidgets('opens from the next holiday too', (tester) async {
      await open(tester);
      await tapAt(tester, find.text('Thai Pongal'));

      expectMonth('January', 2027);
    });

    testWidgets('names the marks of exams, closing dates and load shedding', (
      tester,
    ) async {
      await open(
        tester,
        state: _state(
          items: [
            sampleExam,
            vacancy('a', '2026-12-31', headline: 'Marine Engineer'),
          ],
          power: PowerNow(
            places: [
              PlaceCuts(
                place: home,
                ahead: [shedding(DateTime(2026, 12, 29, 19))],
              ),
            ],
          ),
        ),
      );
      await tapAt(tester, find.byTooltip('2026'));
      await openMonth(tester, 'Dec');

      expect(find.text('Exam'), findsOneWidget);
      expect(find.text('Closing date'), findsOneWidget);
      expect(find.text('Load shedding'), findsOneWidget);
      expect(
        [
          for (final row in tester.widgetList<DateRow>(find.byType(DateRow)))
            row.entries.first.first.day,
        ],
        [11, 23, 25, 29, 31],
      );
      expect(find.text('3 days left'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
    });

    testWidgets('marks only what is followed besides the holidays', (
      tester,
    ) async {
      final marine = vacancy('a', '2027-01-08', headline: 'Marine Engineer');
      await open(tester, state: _state(items: [marine]));
      await openMonth(tester, 'Jan');
      expect(find.text('Marine Engineer closes'), findsOneWidget);

      homeCubit.show(
        homeCubit.state.copyWith(picked: () => const {'gazettes'}),
      );
      await tester.pumpAndSettle();
      expect(find.text('Marine Engineer closes'), findsNothing);
      expect(find.text('Thai Pongal'), findsOneWidget);
    });

    testWidgets('has one row for the applications that close on a day', (
      tester,
    ) async {
      dates.open(DateTime(2027));
      await open(
        tester,
        state: _state(
          items: [
            for (final post in ['Cook', 'Driver', 'Clerk'])
              vacancy(post, '2027-01-08', headline: post),
          ],
        ),
      );
      expect(find.byType(DateRow), findsNWidgets(3));

      await tapAt(tester, find.text('3 applications close'));
      expect(find.text('Friday 8 January'), findsOneWidget);
      await tapAt(tester, find.text('Driver closes'));
      expect(find.text('Applications close'), findsOneWidget);
      expect(find.text('Open the notice'), findsOneWidget);
    });

    testWidgets('says so when there is nothing in it', (tester) async {
      await open(tester);
      await tapAt(tester, find.byTooltip('2026'));
      await openMonth(tester, 'Oct');

      expect(find.text('Nothing in October 2026'), findsOneWidget);
    });

    testWidgets('has arrows to the months beside it, over the new year too', (
      tester,
    ) async {
      dates.open(DateTime(2026, 12));
      await open(tester);

      await tapAt(tester, find.byTooltip('Next month'));
      expectMonth('January', 2027);
      expect(find.text('Thai Pongal'), findsOneWidget);
      expect(dates.state.month, DateTime(2027));

      await tapAt(tester, find.byTooltip('Previous month'));
      expectMonth('December', 2026);
    });

    testWidgets('keeps up with quick taps on an arrow', (tester) async {
      dates.open(DateTime(2027, 5));
      await open(tester, animations: true);

      for (var tap = 0; tap < 3; tap++) {
        await tester.tap(find.byTooltip('Next month'));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();
      expectMonth('August', 2027);
      expect(find.text('Nikini Poya'), findsOneWidget);
      expect(dates.state.month, DateTime(2027, 8));
    });

    testWidgets('has no arrow past the ends of what is known', (tester) async {
      dates.open(DateTime(2027, 12));
      await open(tester);

      VoidCallback? turns(String tooltip) => tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip(tooltip),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed;
      expect(turns('Next month'), isNull);
      expect(turns('Previous month'), isNotNull);
    });

    testWidgets('turns with a swipe over its days, or a flick below them', (
      tester,
    ) async {
      dates.open(DateTime(2027, 5));
      await open(tester);

      await tester.fling(find.byType(MonthPager), const Offset(-300, 0), 1200);
      await tester.pumpAndSettle();
      expectMonth('June', 2027);
      expect(find.text('Poson Poya'), findsOneWidget);

      await tester.fling(find.text('Poson Poya'), const Offset(200, 0), 1200);
      await tester.pumpAndSettle();
      expectMonth('May', 2027);
    });

    testWidgets('leads back to the year by its name, and by back', (
      tester,
    ) async {
      await open(tester);
      await openMonth(tester, 'May');
      await tapAt(
        tester,
        find.descendant(of: find.byType(MonthPage), matching: find.text('May')),
      );
      expect(find.byType(MonthPage), findsNothing);
      expect(find.byType(SmallMonth), findsNWidgets(12));

      await openMonth(tester, 'Jun');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MonthPage), findsNothing);
      expect(find.text('2027'), findsOneWidget);
    });

    testWidgets('holds back only while its tab is on screen', (tester) async {
      dates.open(DateTime(2027, 5));
      await open(tester);

      bool leaves() => tester
          .widget<PopScope<Object?>>(
            find.byWidgetPredicate((widget) => widget is PopScope),
          )
          .canPop;
      expect(leaves(), isFalse);
      shown.value = false;
      await tester.pumpAndSettle();
      expect(leaves(), isTrue);
    });

    testWidgets('can be asked for from another tab', (tester) async {
      await open(tester, animations: true);
      shown.value = false;
      await tester.pumpAndSettle();

      dates.open(DateTime(2027, 3, 22));
      await tester.pumpAndSettle();
      shown.value = true;
      await tester.pumpAndSettle();
      expectMonth('March', 2027);
      expect(find.byType(YearPage), findsNothing);
    });

    testWidgets('leads back to where the year was scrolled', (tester) async {
      await open(tester, text: 2);
      await tester.ensureVisible(monthNamed('Nov'));
      await tester.pumpAndSettle();
      final offset = page(tester).pixels;
      expect(offset, greaterThan(0));

      await openMonth(tester, 'Nov');
      expect(page(tester).pixels, 0);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page(tester).pixels, offset);
    });
  });

  group('the growth', () {
    /// Whether the month is on its way.
    bool growing() => find.byType(Growth).evaluate().isNotEmpty;

    /// Whether May is in its place in the year.
    bool inPlace(WidgetTester tester) => tester
        .widget<Visibility>(
          find.descendant(
            of: monthNamed('May'),
            matching: find.byType(Visibility),
          ),
        )
        .visible;

    testWidgets('takes a month out of the year and back into it', (
      tester,
    ) async {
      await open(tester, animations: true);

      await tester.tap(monthNamed('May'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(growing(), isTrue);
      expect(find.byType(YearPage), findsOneWidget);
      expect(inPlace(tester), isFalse);
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(growing(), isFalse);
      expect(find.byType(YearPage), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(growing(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(MonthPage), findsNothing);
      expect(inPlace(tester), isTrue);
    });

    testWidgets('begins from far down a long month too', (tester) async {
      dates.open(DateTime(2027));
      await open(
        tester,
        state: _state(
          items: [
            for (var day = 10; day < 31; day++) vacancy('$day', '2027-01-$day'),
          ],
        ),
        animations: true,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(page(tester).pixels, greaterThan(500));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SmallMonth), findsNWidgets(12));
      expect(page(tester).pixels, 0);
    });

    testWidgets('turns around when back comes before it is out', (
      tester,
    ) async {
      await open(tester, animations: true);

      await tester.tap(monthNamed('May'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(MonthPage), findsNothing);
      expect(find.byType(SmallMonth), findsNWidgets(12));
      expect(tester.takeException(), isNull);
    });
  });

  group('a day', () {
    /// Three things on the 15th, one on the 22nd.
    HomeState busy() => _state(
      items: [
        timetable('exam-2', 'Scholarship Examination - 2027', '2026-12-01', [
          '2027-01-15',
        ]),
        vacancy('a', '2027-01-15', headline: 'Marine Engineer'),
      ],
    );

    /// Taps a day of the month open where a finger would.
    Future<void> tapDay(WidgetTester tester, int day) async {
      final days = tester.getRect(find.byType(MonthPager));
      final place = dates.state.month!.weekday - 1 + day - 1;
      final width = (days.width - 2 * MonthPager.margin) / 7;
      await tester.tapAt(
        days.topLeft +
            Offset(
              MonthPager.margin + width * (place % 7 + 0.5),
              48 * (place ~/ 7 + 0.5),
            ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('opens the one thing on it', (tester) async {
      dates.open(DateTime(2027));
      await open(tester, state: busy());
      await tapDay(tester, 22);

      expect(find.text('Duruthu Full Moon Poya Day'), findsOneWidget);
      expect(find.text('Add to calendar'), findsOneWidget);
    });

    testWidgets('has a list to pick from when there is more', (tester) async {
      dates.open(DateTime(2027));
      await open(tester, state: busy());
      await tapDay(tester, 15);

      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('Friday 15 January')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.byType(DateRow)),
        findsNWidgets(3),
      );

      await tapAt(
        tester,
        find.descendant(
          of: sheet,
          matching: find.text('Marine Engineer closes'),
        ),
      );
      expect(find.text('Applications close'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
    });

    testWidgets('without anything opens nothing', (tester) async {
      dates.open(DateTime(2027));
      await open(tester, state: busy());
      await tapDay(tester, 14);

      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('is there for a screen reader, and opens the same way', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      dates.open(DateTime(2027));
      await open(tester);

      expect(find.semantics.byLabel('Monday 4 January'), findsOne);
      tester.semantics.tap(
        find.semantics.byLabel('Friday 15 January, Thai Pongal, long weekend'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tamil Thai Pongal Day'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('the sheet', () {
    testWidgets('has the official and Tamil names, the date and what comes '
        'with it', (tester) async {
      dates.open(DateTime(2027));
      await open(tester);
      await tapAt(tester, find.text('Thai Pongal'));

      expect(find.text('Tamil Thai Pongal Day'), findsOneWidget);
      expect(find.text('Its Tamil name'), findsOneWidget);
      expect(find.text('Friday 15 January 2027'), findsOneWidget);
      expect(
        find.text('3 days off, Friday 15 to Sunday 17 January'),
        findsOneWidget,
      );
      expect(find.text('Open the notice'), findsNothing);
      expect(find.text('Share'), findsNothing);
    });

    testWidgets('says when a date may still change', (tester) async {
      dates.open(DateTime(2027, 3));
      await open(tester);
      await tapAt(tester, find.text('Ramazan Festival'));

      expect(find.text('Eid al-Fitr'), findsOneWidget);
      expect(find.text('This date may still change'), findsOneWidget);
    });

    testWidgets('puts a holiday, or all its days off, in the calendar', (
      tester,
    ) async {
      dates.open(DateTime(2027));
      await open(tester);

      await tapAt(tester, find.text('Thai Pongal'));
      await tapAt(tester, find.text('Add to calendar'));
      expect(find.byType(BottomSheet), findsNothing);

      await tapAt(tester, find.text('Thai Pongal'));
      await tapAt(tester, find.text('Add all 3 days off'));

      expect(
        [for (final event in added) (event.title, event.first, event.last)],
        [
          (
            'Tamil Thai Pongal Day',
            DateTime(2027, 1, 15),
            DateTime(2027, 1, 15),
          ),
          ('Long weekend', DateTime(2027, 1, 15), DateTime(2027, 1, 17)),
        ],
      );
      expect(find.text('No calendar app found'), findsNothing);
    });

    testWidgets('says so when the phone has no calendar app', (tester) async {
      hasCalendar = false;
      dates.open(DateTime(2027));
      await open(tester);

      await tapAt(tester, find.text('Thai Pongal'));
      await tapAt(tester, find.text('Add to calendar'));

      expect(find.text('No calendar app found'), findsOneWidget);
    });

    testWidgets('of an exam shares its notice and leads to it', (tester) async {
      dates.open(DateTime(2026, 12));
      await open(tester, state: _state(items: [sampleExam]));
      await tapAt(tester, find.text('O/L 2026'));

      expect(find.text(sampleExam.headlineEn), findsOneWidget);
      expect(find.text('6 exam days'), findsOneWidget);
      expect(find.text('Open the notice'), findsOneWidget);

      await tapAt(tester, find.text('Share'));
      expect(sharing.shared.single, contains('O/L 2026'));
    });
  });

  testWidgets('holds with the largest text on a narrow screen', (tester) async {
    await open(tester, size: const Size(360, 640), text: 2);
    // Two months across, and the rest a scroll away.
    expect(
      tester.getTopLeft(monthNamed('Mar')).dx,
      tester.getTopLeft(monthNamed('Jan')).dx,
    );
    await tester.ensureVisible(monthNamed('Dec'));
    await tester.pumpAndSettle();

    await openMonth(tester, 'Dec');
    expectMonth('December', 2027);
    await tapAt(tester, find.text('Unduvap Poya'));
    expect(find.text('Unduvap Full Moon Poya Day'), findsOneWidget);
  });
}
