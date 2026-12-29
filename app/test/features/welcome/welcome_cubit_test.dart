import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/alerts/alert_switches.dart';
import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/data/interests.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/features/welcome/cubit/welcome_cubit.dart';

import '../../helpers/fake_branch.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_sources.dart';

void main() {
  late AppDatabase database;
  late FeedRepository feed;
  late NowRepository phone;
  late AlertsRepository alerts;
  late FakeNotifier notifier;

  setUp(() {
    database = memoryDatabase();
    feed = FeedRepository(database: database, remote: FakeBranch().branch);
    phone = FakeSources().repository(
      database,
      now: () => DateTime(2026, 10, 20),
    );
    notifier = FakeNotifier();
    alerts = fakeAlerts(database, notifier);
  });

  tearDown(() => database.close());

  WelcomeCubit open({bool fresh = false}) {
    final cubit = WelcomeCubit(
      feed,
      phone,
      alerts,
      fresh: fresh,
      now: () => DateTime(2026, 10, 20),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  test('a fresh install starts with everything, in Colombo', () {
    final state = open(fresh: true).state;

    expect(state.loaded, isTrue);
    expect(state.following, {...Interest.values});
    expect(state.district, 'Colombo');
  });

  test(
    'all of them saved follow the whole feed, elections still off',
    () async {
      await open(fresh: true).save();

      expect(await feed.pickedTopics(), isNull);
      expect(await alerts.switchesOn(), {
        for (final alert in AlertSwitch.values)
          if (alert != AlertSwitch.elections) alert,
      });
    },
  );

  test('what is left out leaves the feed and the alerts', () async {
    final cubit = open(fresh: true)
      ..toggle(Interest.jobs)
      ..toggle(Interest.official)
      ..setDistrict('Galle');
    await cubit.save();

    expect(await feed.pickedTopics(), {'prices', 'rates', 'exams'});
    expect(await feed.gasDistrict(), 'Galle');
    expect(await alerts.switchesOn(), {
      AlertSwitch.prices,
      AlertSwitch.exams,
      AlertSwitch.rates,
      AlertSwitch.holidays,
      AlertSwitch.power,
    });
  });

  test('opened again it has what was saved', () async {
    final first = open(fresh: true)
      ..toggle(Interest.exams)
      ..toggle(Interest.power)
      ..setDistrict('Kandy');
    await first.save();

    final again = open();
    expect(again.state.loaded, isFalse);
    await again.load();

    expect(again.state.loaded, isTrue);
    expect(
      again.state.following,
      {...Interest.values}.difference({Interest.exams, Interest.power}),
    );
    expect(again.state.district, 'Kandy');
  });

  test('an alert turned off in Alerts stays off unless its interest is '
      'changed', () async {
    await alerts.setSwitch(AlertSwitch.jobs, on: false);
    await alerts.setSwitch(AlertSwitch.elections, on: true);

    final cubit = open();
    await cubit.load();
    expect(cubit.state.following, contains(Interest.jobs));
    cubit.toggle(Interest.exams);
    await cubit.save();

    final on = await alerts.switchesOn();
    expect(on, isNot(contains(AlertSwitch.jobs)));
    expect(on, isNot(contains(AlertSwitch.exams)));
    expect(on, contains(AlertSwitch.elections));
  });

  test('without holidays or power cuts their reminders go too', () async {
    await database.saveFile(
      FileRow(
        path: 'datasets/holidays.json',
        body:
            '{"schema": 1, "holidays": '
            '[{"date": "2026-11-08", "name": "Deepavali Festival Day"}]}',
        fetchedAt: DateTime(2026, 10, 20),
      ),
    );
    await storePowerSetup(phone);
    await phone.refresh();
    await alerts.remindHolidays(
      await phone.upcomingHolidays(),
      now: DateTime(2026, 10, 20),
    );
    await alerts.remindCuts(
      await phone.powerNow(),
      now: DateTime(2026, 10, 20),
    );
    expect(notifier.reminders, isNotEmpty);
    expect(notifier.cutReminders, isNotEmpty);

    final cubit = open();
    await cubit.load();
    cubit
      ..toggle(Interest.holidays)
      ..toggle(Interest.power);
    await cubit.save();
    expect(notifier.reminders, isEmpty);
    expect(notifier.cutReminders, isEmpty);

    // And come back with them.
    final again = open();
    await again.load();
    again
      ..toggle(Interest.holidays)
      ..toggle(Interest.power);
    await again.save();
    expect(notifier.reminders, isNotEmpty);
    expect(notifier.cutReminders, isNotEmpty);
  });
}
