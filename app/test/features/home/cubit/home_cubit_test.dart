import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/notice_rows.dart';

import '../../../helpers/fake_branch.dart';
import '../../../helpers/fake_home_widget.dart';
import '../../../helpers/fake_notifier.dart';
import '../../../helpers/fake_sources.dart';

void main() {
  late AppDatabase database;
  late FakeBranch remote;
  late DateTime now;
  late FeedRepository feed;
  late FakeSources sources;
  late HomeCubit cubit;
  late FakeNotifier notifier;
  late FakeHomeScreenWidget homeWidget;

  setUp(() {
    database = memoryDatabase();
    remote = FakeBranch()
      ..putMonth('2026-10', [
        item('gazette-2510-20', '2026-10-12'),
        item('exam-2479', '2026-10-01', topic: 'exams'),
      ]);
    now = DateTime(2026, 10, 16, 9);
    feed = FeedRepository(
      database: database,
      remote: remote.branch,
      now: () => now,
    );
    sources = FakeSources();
    notifier = FakeNotifier();
    homeWidget = FakeHomeScreenWidget();
    cubit = HomeCubit(
      feed,
      sources.repository(database, now: () => now),
      fakeAlerts(database, notifier),
      homeWidget,
      now: () => now,
    );
  });

  tearDown(() async {
    await cubit.close();
    await database.close();
  });

  List<String> visible() => [
    for (final item in cubit.state.visibleItems!) item.id,
  ];

  Future<void> pick(Set<String>? topics) async {
    await feed.setPickedTopics(topics);
    await cubit.choicesSaved();
  }

  test('watching refreshes a stale feed and shows its items', () async {
    await cubit.watch();

    expect(cubit.state.failed, isFalse);
    expect(visible(), ['gazette-2510-20', 'exam-2479']);
  });

  test('load shedding reminders are set from what the app shows', () async {
    await storePowerSetup(FakeSources().repository(database));

    await cubit.watch();

    expect(
      [for (final reminder in notifier.cutReminders) reminder.at],
      [DateTime(2026, 10, 20, 19), DateTime(2026, 10, 21, 16)],
    );
  });

  test(
    'load shedding reminders are set again once exact alarms are allowed',
    () async {
      await storePowerSetup(FakeSources().repository(database));
      notifier.exactAllowed = false;
      await cubit.watch();
      final set = notifier.cutRemindersSet;

      // Allowed in Android's settings, then back in the app.
      notifier.exactAllowed = true;
      await cubit.resume();

      expect(notifier.cutRemindersSet, greaterThan(set));
    },
  );

  test(
    'the home-screen widget gets the numbers once a refresh, if they changed',
    () async {
      await cubit.watch();
      expect(homeWidget.shown, [cubit.state.nowCard]);

      await cubit.reloadNow();
      expect(homeWidget.shown, hasLength(1));
    },
  );

  test('a number shows once its own source answers', () async {
    final answers = Completer<void>();
    sources.slow['psc.gov.lk'] = answers.future;

    final watched = cubit.watch();
    final early = await cubit.stream.firstWhere(
      (state) =>
          state.nowCard != null &&
          state.nowCard!.fuel.isNotEmpty &&
          state.nowCard!.rates.isNotEmpty,
    );
    expect(early.refreshing, isTrue);

    answers.complete();
    await watched;
    expect(cubit.state.refreshing, isFalse);
  });

  test('what changes while the numbers are read is read once, after', () async {
    await cubit.watch();

    final reading = cubit.reloadNow();
    await database.saveRates([const RateRow(day: '2026-10-16', rate: 340)]);
    expect(cubit.reloadNow(), same(reading));
    expect(cubit.reloadNow(), same(reading));
    await reading;

    expect(cubit.state.nowCard!.rates.first.rate, 340);
  });

  test(
    'a file the app cannot read leaves the feed, and the numbers it had',
    () async {
      await cubit.watch();
      final card = cubit.state.nowCard;
      expect(card, isNotNull);

      await database.saveFile(
        FileRow(
          path: 'datasets/usd-lkr.json',
          body: 'not JSON',
          fetchedAt: now,
        ),
      );
      await cubit.reloadNow();

      expect(cubit.state.nowCard, card);
      expect(visible(), ['gazette-2510-20', 'exam-2479']);

      // Not even the first time.
      final again = HomeCubit(
        feed,
        sources.repository(database, now: () => now),
        fakeAlerts(database, notifier),
        homeWidget,
        now: () => now,
      );
      addTearDown(again.close);
      await again.reloadNow();
      expect(again.state.nowCard, const NowData());
    },
  );

  test('a failed refresh keeps the items already shown', () async {
    await cubit.watch();
    remote.offline = true;

    await cubit.refresh();

    expect(cubit.state.failed, isTrue);
    expect(cubit.state.refreshing, isFalse);
    expect(cubit.state.items, hasLength(2));
  });

  test('a first refresh that fails leaves an empty, failed feed', () async {
    remote.offline = true;

    await cubit.watch();

    expect(cubit.state.failed, isTrue);
    expect(cubit.state.items, isEmpty);
  });

  test('Notices lists what is picked on top of it', () async {
    await cubit.watch();

    cubit.showNotices(NoticeFilter.exams);
    expect(visible(), ['exam-2479']);

    cubit.showNotices(NoticeFilter.official);
    expect(visible(), ['gazette-2510-20']);

    // A pill lists its own, also what For you leaves out.
    await pick({'exams'});
    expect(visible(), ['gazette-2510-20']);
    cubit.showNotices(NoticeFilter.forYou);
    expect(visible(), ['exam-2479']);
  });

  test('For you has the topics picked, and stays that way', () async {
    List<String> forYou() => [for (final item in cubit.state.forYou!) item.id];
    await cubit.watch();
    expect(forYou(), ['gazette-2510-20', 'exam-2479']);

    await pick({'exams', 'jobs'});
    expect(forYou(), ['exam-2479']);
    expect(await feed.pickedTopics(), {'exams', 'jobs'});

    await pick(null);
    expect(forYou(), ['gazette-2510-20', 'exam-2479']);
  });

  test('a fresh install marks nothing new', () async {
    await cubit.watch();

    expect(cubit.state.items!.where(cubit.state.isNew), isEmpty);
  });

  test('items that arrived since the last visit are new, history is not, and '
      'leaving clears them', () async {
    await cubit.watch();
    now = now.add(const Duration(hours: 1));
    await cubit.leave();
    remote.putMonth('2026-10', [
      item('gazette-2510-21', '2026-10-15'),
      item('gazette-2510-20', '2026-10-12'),
      item('exam-2479', '2026-10-01', topic: 'exams'),
    ]);
    remote.putMonth('2026-02', [item('gazette-2477-45', '2026-02-28')]);
    now = now.add(const Duration(hours: 3));

    await cubit.resume();

    final fresh = [
      for (final item in cubit.state.items!)
        if (cubit.state.isNew(item)) item.id,
    ];
    expect(fresh, ['gazette-2510-21']);

    now = now.add(const Duration(minutes: 5));
    await cubit.leave();
    await cubit.resume();
    expect(cubit.state.items!.where(cubit.state.isNew), isEmpty);
  });

  test('asks for the notification permission once, after a refresh that '
      'brings the feed', () async {
    remote.offline = true;
    await cubit.watch();
    expect(notifier.permissionRequests, 0);

    remote.offline = false;
    await cubit.refresh();
    await cubit.refresh();

    expect(notifier.permissionRequests, 1);
  });

  test('coming back shows items a background sync stored', () async {
    // The background sync opens the same file through its own connection,
    // whose writes the app's queries don't see by themselves.
    final folder = await Directory.systemTemp.createTemp('lanka_radar_');
    final path = '${folder.path}/lanka_radar.sqlite';
    final app = AppDatabase(NativeDatabase(File(path)));
    final background = AppDatabase(NativeDatabase(File(path)));
    final home = HomeCubit(
      FeedRepository(database: app, remote: remote.branch, now: () => now),
      FakeSources().repository(app, now: () => now),
      fakeAlerts(app),
      FakeHomeScreenWidget(),
      now: () => now,
    );
    addTearDown(() async {
      await home.close();
      await app.close();
      await background.close();
      await folder.delete(recursive: true);
    });
    await home.watch();
    await home.leave();
    remote.putMonth('2026-10', [
      item('gazette-2510-21', '2026-10-15'),
      item('gazette-2510-20', '2026-10-12'),
      item('exam-2479', '2026-10-01', topic: 'exams'),
    ]);
    now = now.add(const Duration(hours: 3));
    await FeedRepository(
      database: background,
      remote: remote.branch,
      now: () => now,
    ).refresh();

    await home.resume();
    await pumpEventQueue();

    expect(home.state.items, hasLength(3));
  });

  group('the first open', () {
    HomeCubit another() => HomeCubit(
      feed,
      sources.repository(database, now: () => now),
      fakeAlerts(database, notifier),
      homeWidget,
      now: () => now,
    );

    test('is one with nothing read, left or watched yet', () async {
      expect(await cubit.firstOpen(), isTrue);

      await feed.saveVisit(now);
      expect(await another().firstOpen(), isFalse);
    });

    test("isn't one after a refresh", () async {
      await feed.refresh();

      expect(await cubit.firstOpen(), isFalse);
    });

    test("isn't one with a place watched", () async {
      await storePowerSetup(sources.repository(database));

      expect(await cubit.firstOpen(), isFalse);
    });

    test('keeps the notification permission for after its question', () async {
      await cubit.firstOpen();
      await cubit.watch();
      expect(notifier.permissionRequests, 0);

      await cubit.answered();
      expect(notifier.permissionRequests, 1);
    });

    test('answered before the feed came, asks for the permission with '
        'it', () async {
      remote.offline = true;
      await cubit.firstOpen();
      await cubit.watch();
      await cubit.answered();
      expect(notifier.permissionRequests, 0);

      remote.offline = false;
      await cubit.refresh();
      expect(notifier.permissionRequests, 1);
    });
  });

  test('what was picked and the district show once they are saved', () async {
    await cubit.watch();
    expect(cubit.state.picked, isNull);

    await feed.setPickedTopics({'exams'});
    await feed.setGasDistrict('Galle');
    await cubit.choicesSaved();

    expect(cubit.state.forYou!.map((item) => item.id), ['exam-2479']);
    expect(cubit.state.gasDistrict, 'Galle');
  });
}
