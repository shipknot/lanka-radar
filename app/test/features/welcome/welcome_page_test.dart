import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lanka_radar/app/app.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/core/alerts/alert_switches.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/features/welcome/view/welcome_page.dart';

import '../../helpers/fake_branch.dart';
import '../../helpers/fake_notifier.dart';
import '../../helpers/fake_sources.dart';

void main() {
  late AppDatabase database;
  late FakeBranch remote;
  late FeedRepository feed;
  late FakeNotifier notifier;

  setUp(() {
    database = memoryDatabase();
    remote = FakeBranch()
      ..putMonth('2026-10', [
        item('gazette-2510-20', '2026-10-12', headline: 'A gazette'),
        item('exam-2479', '2026-10-01', topic: 'exams', headline: 'An exam'),
      ]);
    feed = FeedRepository(database: database, remote: remote.branch);
    notifier = FakeNotifier();
  });

  tearDown(() => database.close());

  /// Lets the database and the fake branch answer, then the screen catch up.
  Future<void> settle(WidgetTester tester) async {
    for (var round = 0; round < 3; round++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  Future<void> open(WidgetTester tester, {double text = 1}) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      LankaRadarApp(
        feed: feed,
        now: FakeSources().repository(database),
        alerts: fakeAlerts(database, notifier),
        pdfs: PdfStore(
          database: database,
          client: MockClient((request) async => http.Response('', 404)),
          folder: () async => Directory.systemTemp,
        ),
        tabs: TabSelection(),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await settle(tester);
  }

  testWidgets('a fresh install asks what to follow, then shows it', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('What do you want to follow?'), findsOneWidget);
    // Android's own question isn't put on top of this one.
    expect(notifier.permissionRequests, 0);

    await tap(tester, 'Official notices');
    await tap(tester, 'Colombo');
    await tap(tester, 'Galle');
    await tap(tester, 'Start');

    expect(find.byType(WelcomePage), findsNothing);
    // The feed was read behind it.
    expect(find.text('An exam'), findsOneWidget);
    expect(find.text('A gazette'), findsNothing);
    expect(await feed.pickedTopics(), {'prices', 'rates', 'jobs', 'exams'});
    expect(await feed.gasDistrict(), 'Galle');
    expect(
      await fakeAlerts(database).switchesOn(),
      isNot(contains(AlertSwitch.taxes)),
    );
    expect(notifier.permissionRequests, 1);
  });

  testWidgets('skipped, it leaves everything on', (tester) async {
    await open(tester);

    await tap(tester, 'Jobs');
    await tap(tester, 'Skip');

    expect(find.byType(WelcomePage), findsNothing);
    expect(find.text('A gazette'), findsOneWidget);
    expect(await feed.pickedTopics(), isNull);
    expect(await fakeAlerts(database).switchesOn(), contains(AlertSwitch.jobs));
    expect(notifier.permissionRequests, 1);
  });

  testWidgets('tapped twice, it closes once', (tester) async {
    await open(tester);

    await tester.tap(find.text('Start'));
    await tester.tap(find.text('Skip'));
    await tester.tap(find.text('Start'), warnIfMissed: false);
    await settle(tester);

    expect(find.byType(WelcomePage), findsNothing);
    expect(find.text('A gazette'), findsOneWidget);
  });

  testWidgets("Android's back skips it", (tester) async {
    await open(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(find.byType(WelcomePage), findsNothing);
    expect(notifier.permissionRequests, 1);
  });

  testWidgets('an update never asks', (tester) async {
    await usedBefore(database);

    await open(tester);

    expect(find.byType(WelcomePage), findsNothing);
    expect(find.text('A gazette'), findsOneWidget);
  });

  testWidgets('the menu opens it with what is followed now', (tester) async {
    await usedBefore(database);
    await feed.setPickedTopics({'prices', 'rates', 'jobs', 'exams'});
    await feed.setGasDistrict('Galle');
    final semantics = tester.ensureSemantics();
    await open(tester);
    expect(find.text('A gazette'), findsNothing);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tap(tester, 'Topics and district');

    expect(find.text('What do you want to follow?'), findsNothing);
    expect(find.text('Skip'), findsNothing);
    expect(find.text('Galle'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Official notices')),
      isSemantics(hasCheckedState: true, isChecked: false),
    );
    expect(
      tester.getSemantics(find.text('Exams')),
      isSemantics(hasCheckedState: true, isChecked: true),
    );

    await tap(tester, 'Official notices');
    await tap(tester, 'Save');

    expect(find.byType(WelcomePage), findsNothing);
    expect(find.text('A gazette'), findsOneWidget);
    expect(await feed.pickedTopics(), isNull);
    semantics.dispose();
  });

  testWidgets('it fits the smallest screen with the largest text', (
    tester,
  ) async {
    await open(tester, text: 2);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text('Your district'), 200);
    expect(tester.takeException(), isNull);
    expect(find.text('Start').hitTestable(), findsOneWidget);
  });
}
