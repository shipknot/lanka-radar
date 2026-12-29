import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/choice_pills.dart';
import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/location.dart';
import 'package:lanka_radar/core/sharing.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';
import 'package:lanka_radar/features/power/view/map_picker_page.dart';
import 'package:lanka_radar/features/power/view/power_tab.dart';
import 'package:lanka_radar/features/power/widgets/osm.dart';
import 'package:lanka_radar/features/power/widgets/power_radar.dart';

import '../../helpers/fake_branch.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_sharing.dart';
import '../../helpers/fake_sources.dart';
import '../../helpers/fake_system_settings.dart';

/// In Gampaha's area too, away from every cut there.
const _work = Place(
  id: 'work',
  name: 'Work',
  province: westernNorth,
  area: gampaha,
  point: (lat: 7.2, lon: 79.9),
);

void main() {
  late DateTime now;
  late AppDatabase database;
  late FakeSources sources;
  late NowRepository phone;
  late FakeSharing sharing;
  late FakeNotifier notifier;
  late AlertsRepository alerts;
  late FakeSystemSettings settings;
  late List<Uri> opened;

  /// Whether Power is the tab that shows.
  late ValueNotifier<bool> shown;

  setUp(() {
    now = DateTime(2026, 10, 20, 11);
    database = memoryDatabase();
    sources = FakeSources();
    phone = sources.repository(database, now: () => now);
    sharing = FakeSharing();
    notifier = FakeNotifier();
    alerts = fakeAlerts(database, notifier);
    settings = FakeSystemSettings();
    opened = [];
    shown = ValueNotifier(true);
  });

  tearDown(() async {
    shown.dispose();
    await database.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var round = 0; round < 4; round++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  Future<PowerCubit> open(
    WidgetTester tester, {
    Locate locate = _gampaha,
  }) async {
    // As with Android's "Remove animations": the radar stands still, so the
    // screen settles.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final cubit = PowerCubit(phone);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: phone),
          RepositoryProvider.value(value: alerts),
          RepositoryProvider<Sharing>.value(value: sharing),
        ],
        child: NoMapTiles(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: BlocProvider.value(
                value: cubit,
                child: ValueListenableBuilder(
                  valueListenable: shown,
                  builder: (context, shown, tab) =>
                      TickerMode(enabled: shown, child: tab!),
                  child: PowerTab(
                    open: (url) async {
                      opened.add(url);
                      return true;
                    },
                    locate: locate,
                    settings: settings,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(cubit.show);
    await settle(tester);
    return cubit;
  }

  /// Picks [option] from the sheet that the row [tile] opens.
  Future<void> pick(WidgetTester tester, String tile, String option) async {
    await reach(tester, find.text(tile));
    await tester.tap(find.text(tile));
    await tester.pumpAndSettle();
    final choice = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(option),
    );
    await tester.scrollUntilVisible(
      choice,
      100,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(choice);
    await settle(tester);
  }

  Future<List<String>> saved(WidgetTester tester) async => [
    for (final place in (await tester.runAsync(phone.powerSetup))!.places)
      place.name,
  ];

  Finder button(String label) => find.widgetWithText(FilledButton, label);

  Finder pill(String name) =>
      find.descendant(of: find.byType(ChoicePills), matching: find.text(name));

  /// Scrolls to the row of the place [name] and gives it.
  Future<Finder> row(WidgetTester tester, String name) async {
    final row = find.widgetWithText(EntryRow, name);
    await reach(tester, row);
    return row;
  }

  testWidgets('starts by inviting a place', (tester) async {
    await open(tester);

    expect(find.text('Watch for power cuts'), findsOneWidget);
    await tester.tap(button('Add your home'));
    await settle(tester);
    expect(find.text('New place'), findsOneWidget);
  });

  testWidgets(
    'a new place is kept only on Save, and Save points out what is missing',
    (tester) async {
      await open(tester);
      await tester.tap(button('Add your home'));
      await settle(tester);

      await tester.tap(button('Add place'));
      await settle(tester);
      expect(find.text('Set where it is'), findsOneWidget);
      await reach(tester, find.text('Pick its CEB area'));
      expect(find.text('Pick its CEB area'), findsOneWidget);
      expect(await saved(tester), isEmpty);

      await tester.tap(find.text('Use my location'));
      await settle(tester);
      expect(find.text('Change'), findsOneWidget);
      await pick(tester, 'Province', 'Western Province North');
      await pick(tester, 'Area', 'Gampaha');
      await tester.tap(button('Add place'));
      await settle(tester);

      expect(find.text('Home added. Checking for cuts there.'), findsOneWidget);
      expect(await saved(tester), ['Home']);
      expect(find.text('No power at Home'), findsOneWidget);
      expect(find.text('A breakdown'), findsOneWidget);
      expect(find.text('Reported 09:24'), findsOneWidget);
    },
  );

  testWidgets('the first place added offers on-time reminders, once', (
    tester,
  ) async {
    notifier.exactAllowed = false;
    await open(tester);
    await tester.tap(button('Add your home'));
    await settle(tester);
    await tester.tap(find.text('Use my location'));
    await settle(tester);
    await pick(tester, 'Province', 'Western Province North');
    await pick(tester, 'Area', 'Gampaha');
    await tester.tap(button('Add place'));
    await settle(tester);

    expect(find.text('On-time reminders'), findsOneWidget);
    await tester.tap(button('Allow'));
    await settle(tester);

    expect(find.text('On-time reminders'), findsNothing);
    expect(settings.opened, ['alarms']);
    expect(await tester.runAsync(alerts.offerAlarmsOnce), isFalse);
  });

  testWidgets(
    'the map starts from the phone and takes the spot under the pin',
    (tester) async {
      await open(tester);
      await tester.tap(button('Add your home'));
      await settle(tester);

      await tester.tap(find.text('Pick on map'));
      await settle(tester);
      expect(find.byType(MapPickerPage), findsOneWidget);
      expect(find.text('Where is Home?'), findsOneWidget);
      expect(find.text('Put the pin on the building.'), findsOneWidget);

      await tester.tap(button('Use this spot'));
      await settle(tester);
      expect(find.text('Change'), findsOneWidget);
    },
  );

  testWidgets('a long press on a cut at a place shares it', (tester) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);

    await tester.longPress(find.text('No power at Home'));
    await tester.longPress(await row(tester, 'Home'));

    expect(sharing.shared, hasLength(2));
    expect(sharing.shared.toSet(), hasLength(1));
    expect(sharing.shared.first, startsWith('Power cut in Gampaha'));
    expect(sharing.shared.first, isNot(contains('Home')));
  });

  testWidgets('closing with changes asks first, and discards them', (
    tester,
  ) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);

    await tester.tap(await row(tester, 'Home'));
    await settle(tester);
    await tester.tap(pill('Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(button('Discard'));
    await settle(tester);

    expect(find.text('Edit place'), findsNothing);
    expect(await saved(tester), ['Home']);
  });

  testWidgets('a renamed place is saved, with a word to say so', (
    tester,
  ) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);

    await tester.tap(await row(tester, 'Home'));
    await settle(tester);
    await tester.tap(pill('Work'));
    await tester.pumpAndSettle();
    await tester.tap(button('Save changes'));
    await settle(tester);

    expect(find.text('Changes to Work saved'), findsOneWidget);
    expect(await saved(tester), ['Work']);
  });

  testWidgets("a place's page names the load shedding group it is in", (
    tester,
  ) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);

    await tester.tap(await row(tester, 'Home'));
    await settle(tester);

    await reach(tester, find.text('Group V'));
    expect(find.text('Group V'), findsOneWidget);
  });

  testWidgets("lists its group's load shedding, on days that have some", (
    tester,
  ) async {
    await tester.runAsync(() => storePowerSetup(phone));
    final cubit = await open(tester);

    await reach(tester, find.text('Tomorrow'));
    expect(find.text('Load shedding'), findsOneWidget);
    expect(find.text('19:30 to 20:30'), findsOneWidget);
    expect(find.text('16:30 to 17:30'), findsOneWidget);

    now = DateTime(2026, 10, 22, 11);
    sources.powerSchedule = '[]';
    await tester.runAsync(cubit.show);
    await settle(tester);
    expect(find.text('Load shedding'), findsNothing);
  });

  testWidgets('removing asks first, and can be undone', (tester) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);

    await tester.tap(await row(tester, 'Home'));
    await settle(tester);
    await tester.tap(find.byTooltip('Remove place'));
    await tester.pumpAndSettle();
    expect(find.text('Remove Home?'), findsOneWidget);
    await tester.tap(button('Remove'));
    await settle(tester);

    expect(find.text('Home removed'), findsOneWidget);
    expect(await saved(tester), isEmpty);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(await saved(tester), ['Home']);
    expect(find.text('No power at Home'), findsOneWidget);
  });

  testWidgets('says why the location could not be read', (tester) async {
    await open(
      tester,
      locate: () async => throw const LocateException(LocateFailure.denied),
    );
    await tester.tap(button('Add your home'));
    await settle(tester);

    await tester.tap(find.text('Use my location'));
    await settle(tester);

    expect(
      find.text('Allow location for Lanka Radar to use it.'),
      findsOneWidget,
    );
  });

  testWidgets('says when EDLCare is not answering, and tries again', (
    tester,
  ) async {
    await tester.runAsync(() => storePowerSetup(phone));
    sources.offline = true;
    final cubit = await open(tester);

    expect(find.text("Couldn't check Home"), findsOneWidget);

    sources.offline = false;
    await tester.tap(button('Try again'));
    await settle(tester);
    expect(cubit.state.check, PowerCheck.done);
    expect(find.text('No power at Home'), findsOneWidget);
  });

  testWidgets('a cut seen before EDLCare went quiet is told as past', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await storePowerSetup(phone);
      await phone.refreshPower();
    });
    now = now.add(const Duration(hours: 1));
    sources.offline = true;
    await open(tester);

    expect(find.text('Power was off at Home'), findsOneWidget);
    expect(find.text('No power'), findsNothing);
    final home = await row(tester, 'Home');
    expect(
      find.descendant(of: home, matching: find.text('Was off')),
      findsOneWidget,
    );
    // Nobody knows that it still is, so there is nothing to tell others.
    await tester.longPress(home);
    expect(sharing.shared, isEmpty);
  });

  testWidgets('with several places, a tap on a name shows another', (
    tester,
  ) async {
    await tester.runAsync(
      () => phone.savePowerSetup(const PowerSetup(places: [_work, home])),
    );
    await open(tester);

    expect(find.text('Power is on at Work'), findsOneWidget);
    expect(tester.widget<ChoicePills>(find.byType(ChoicePills)).dots, {
      1: 'No power',
    });

    await tester.tap(pill('Home'));
    await settle(tester);
    expect(find.text('No power at Home'), findsOneWidget);
  });

  testWidgets('shows the cuts around, and how long the power was off', (
    tester,
  ) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);

    expect(find.byType(PowerRadar), findsOneWidget);
    await reach(tester, find.text('Around you'));
    expect(find.text('checked 11:00'), findsOneWidget);
    await reach(
      tester,
      find.text('Work on the lines and trees being cut, 5,513 homes'),
    );
    await reach(tester, find.text('Hours without power'));
    expect(find.text('1.5 hours today'), findsOneWidget);
  });

  testWidgets('a place that was left unfinished is finished on its page', (
    tester,
  ) async {
    await tester.runAsync(
      () => phone.savePowerSetup(
        const PowerSetup(
          places: [Place(id: 'home', name: 'Home')],
        ),
      ),
    );
    await open(tester);

    expect(find.text('Finish setting up Home'), findsOneWidget);
    await tester.tap(button('Finish'));
    await settle(tester);
    expect(find.text('Edit place'), findsOneWidget);
  });

  testWidgets("leads to EDLCare's own map", (tester) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);

    await reach(tester, find.text("EDLCare's outage map"));
    await tester.tap(find.text("EDLCare's outage map"));

    expect(opened, [EdlCare.outageMap]);
  });

  testWidgets('asks for the areas around, and again, only while it shows', (
    tester,
  ) async {
    await tester.runAsync(() => storePowerSetup(phone));
    shown.value = false;
    await open(tester);
    expect(sources.areaQueries, ['49']);

    shown.value = true;
    await settle(tester);
    expect(sources.areaQueries, hasLength(7));

    now = now.add(const Duration(hours: 1));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(hours: 1));
    await settle(tester);
    expect(sources.areaQueries, hasLength(7));

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(sources.areaQueries, hasLength(14));
  });

  testWidgets('left open, it looks again every quarter hour', (tester) async {
    await tester.runAsync(() => storePowerSetup(phone));
    await open(tester);
    int looks() => sources.areaQueries.where((area) => area == '49').length;
    expect(looks(), 1);

    now = now.add(const Duration(minutes: 14));
    await tester.pump(const Duration(minutes: 1));
    await settle(tester);
    expect(looks(), 1);

    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(minutes: 1));
    await settle(tester);
    expect(looks(), 2);
  });
}

/// Scrolls the place page until [finder] is on screen.
Future<void> reach(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<GeoPoint> _gampaha() async => gampahaHome;
