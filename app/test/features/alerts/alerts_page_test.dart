import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/alerts/alert_switches.dart';
import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/alerts/view/alerts_page.dart';

import '../../helpers/fake_branch.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_sources.dart';
import '../../helpers/fake_system_settings.dart';

void main() {
  late AppDatabase database;
  late FakeNotifier notifier;
  late AlertsRepository alerts;
  late FakeSystemSettings settings;

  setUp(() {
    database = memoryDatabase();
    notifier = FakeNotifier();
    alerts = fakeAlerts(database, notifier);
    settings = FakeSystemSettings();
  });

  tearDown(() => database.close());

  Future<void> settle(WidgetTester tester) async {
    for (var round = 0; round < 3; round++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  /// The page on a phone, long enough to show it all.
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 3900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: alerts),
          RepositoryProvider.value(value: FakeSources().repository(database)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: AlertsPage(settings: settings),
        ),
      ),
    );
    await settle(tester);
  }

  bool switchOn(WidgetTester tester, String label) => tester
      .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, label))
      .value;

  testWidgets('shows the switches as they start, and keeps a change', (
    tester,
  ) async {
    await open(tester);

    expect(switchOn(tester, 'Prices'), isTrue);
    expect(switchOn(tester, 'Wages and labour'), isTrue);
    expect(switchOn(tester, 'Elections'), isFalse);
    expect(find.text('Notifications are off'), findsNothing);

    await tester.scrollUntilVisible(find.text('Elections'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elections'));
    await settle(tester);

    expect(switchOn(tester, 'Elections'), isTrue);
    expect(
      await tester.runAsync(alerts.switchesOn),
      contains(AlertSwitch.elections),
    );
  });

  testWidgets('the Holiday reminders switch schedules them, or none', (
    tester,
  ) async {
    final soon = DateTime.now().add(const Duration(days: 5));
    await tester.runAsync(
      () => database.saveFile(
        FileRow(
          path: 'datasets/holidays.json',
          body: jsonEncode({
            'schema': 1,
            'holidays': [
              {'date': isoDay(soon), 'name': 'A holiday', 'tentative': false},
            ],
          }),
          fetchedAt: DateTime.now(),
        ),
      ),
    );
    await open(tester);

    await tester.tap(find.text('Holiday reminders'));
    await settle(tester);
    expect(switchOn(tester, 'Holiday reminders'), isFalse);
    expect(notifier.reminders, isEmpty);

    await tester.tap(find.text('Holiday reminders'));
    await settle(tester);
    expect(notifier.reminders.single.holiday.name, 'A holiday');
  });

  testWidgets('quiet hours run 22:00 to 06:00 and can be turned off', (
    tester,
  ) async {
    await open(tester);
    await tester.scrollUntilVisible(find.text('22:00 to 06:00'), 100);
    await tester.pumpAndSettle();

    expect(switchOn(tester, 'Hold alerts'), isTrue);
    expect(
      find.text('Notices come after 06:00, power cuts are left out'),
      findsOneWidget,
    );

    await tester.tap(find.text('Hold alerts'));
    await settle(tester);

    expect((await tester.runAsync(alerts.quietHours))!.on, isFalse);
    expect(
      find.text('Notices come after 06:00, power cuts are left out'),
      findsNothing,
    );

    await tester.tap(find.text('22:00 to 06:00'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsNothing);
  });

  group('picking the quiet hours', () {
    Future<void> start(WidgetTester tester) async {
      await open(tester);
      await tester.scrollUntilVisible(find.text('22:00 to 06:00'), 100);
      await tester.pumpAndSettle();
      await tester.tap(find.text('22:00 to 06:00'));
      await tester.pumpAndSettle();
    }

    Future<void> type(WidgetTester tester, String hour, String minute) async {
      await tester.tap(find.byTooltip('Switch to text input mode'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), hour);
      await tester.enterText(find.byType(TextField).at(1), minute);
    }

    testWidgets('asks for the start, then the end, and keeps both', (
      tester,
    ) async {
      await start(tester);
      expect(find.text('Quiet from'), findsOneWidget);
      await type(tester, '23', '30');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Quiet until'), findsOneWidget);
      await type(tester, '05', '15');
      await tester.tap(find.text('OK'));
      await settle(tester);

      expect(find.text('23:30 to 05:15'), findsOneWidget);
      expect(
        find.text('Notices come after 05:15, power cuts are left out'),
        findsOneWidget,
      );
      final kept = (await tester.runAsync(alerts.quietHours))!;
      expect((kept.start, kept.end), (23 * 60 + 30, 5 * 60 + 15));
    });

    testWidgets('leaving either picker changes nothing', (tester) async {
      await start(tester);
      await type(tester, '23', '30');
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await settle(tester);

      expect(find.text('22:00 to 06:00'), findsOneWidget);
      expect((await tester.runAsync(alerts.quietHours))!.start, 22 * 60);
    });
  });

  testWidgets('says when notifications are off, and opens their settings', (
    tester,
  ) async {
    notifier.allowed = false;
    await open(tester);

    await tester.tap(find.text('Notifications are off'));

    expect(settings.opened, ['notifications']);
  });

  testWidgets(
    'says when reminders may be late, opens Alarms & reminders, and sets '
    'them again once allowed',
    (tester) async {
      notifier.exactAllowed = false;
      await tester.runAsync(
        () => storePowerSetup(FakeSources().repository(database)),
      );
      await open(tester);

      await tester.tap(find.text('Reminders may be late'));
      expect(settings.opened, ['alarms']);

      // Allowed in Android's settings, then back in the app.
      notifier.exactAllowed = true;
      final set = notifier.cutRemindersSet;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);

      expect(find.text('Reminders may be late'), findsNothing);
      expect(notifier.cutRemindersSet, greaterThan(set));
    },
  );

  testWidgets('without a place, late reminders are not mentioned', (
    tester,
  ) async {
    notifier.exactAllowed = false;
    await open(tester);

    expect(find.text('Reminders may be late'), findsNothing);
  });

  testWidgets('the battery row shows the last sync and opens app info', (
    tester,
  ) async {
    await tester.runAsync(
      () => alerts.syncRan(DateTime.now().subtract(const Duration(hours: 1))),
    );
    await open(tester);

    await tester.scrollUntilVisible(find.text('Battery settings'), 100);
    await tester.pumpAndSettle();
    expect(find.textContaining('Last sync'), findsOneWidget);
    expect(find.textContaining('if alerts come late'), findsNothing);

    await tester.tap(find.text('Battery settings'));

    expect(settings.opened, ['app']);
  });

  testWidgets('a late background sync brings a word on what helps', (
    tester,
  ) async {
    await tester.runAsync(
      () => alerts.syncRan(DateTime.now().subtract(const Duration(hours: 7))),
    );
    await open(tester);

    await tester.scrollUntilVisible(find.text('Battery settings'), 100);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Allow all battery use if alerts come late'),
      findsOneWidget,
    );
  });

  testWidgets('before any background sync, the battery row says so', (
    tester,
  ) async {
    await open(tester);

    await tester.scrollUntilVisible(find.text('Battery settings'), 100);
    await tester.pumpAndSettle();
    expect(find.text('No background sync yet'), findsOneWidget);
  });
}
