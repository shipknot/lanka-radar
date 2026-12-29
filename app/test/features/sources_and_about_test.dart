import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/app_info.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/radar.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/about/view/about_page.dart';
import 'package:lanka_radar/features/sources/view/sources_page.dart';

import '../helpers/fake_branch.dart';
import '../helpers/fake_sources.dart';

void main() {
  late AppDatabase database;
  late FakeSources sources;
  late NowRepository phone;

  setUp(() {
    database = memoryDatabase();
    sources = FakeSources();
    phone = sources.repository(database);
  });

  tearDown(() => database.close());

  Future<void> settle(WidgetTester tester) async {
    for (var round = 0; round < 3; round++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  Future<void> openSources(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepositoryProvider.value(
        value: phone,
        child: MaterialApp(theme: AppTheme.light, home: const SourcesPage()),
      ),
    );
    await settle(tester);
  }

  testWidgets('Sources lists what GitHub and the phone read, with failures and '
      'a paused source', (tester) async {
    final checked = DateTime.now().toUtc().toIso8601String();
    await tester.runAsync(() async {
      // Read on an earlier sync; offline now, that copy stands.
      await database.saveFile(
        FileRow(
          path: 'switches.json',
          body: '{"paused": ["psc"]}',
          fetchedAt: DateTime.now(),
        ),
      );
      await database.saveFile(
        FileRow(
          path: 'status.json',
          body: jsonEncode({
            'schema': 1,
            'checked': checked,
            'sources': {
              'gazettes': {
                'lastRun': checked,
                'lastSuccess': checked,
                'lastError': null,
                'failures': 0,
              },
            },
          }),
          fetchedAt: DateTime.now(),
        ),
      );
      sources.offline = true;
      await phone.refresh();
    });

    await openSources(tester);

    expect(find.text('Read by GitHub'), findsOneWidget);
    expect(find.text('Gazettes'), findsOneWidget);
    expect(find.textContaining('Last run'), findsOneWidget);
    expect(find.text('Read by this phone'), findsOneWidget);
    expect(find.text('Fuel prices'), findsOneWidget);
    expect(find.text('Market prices'), findsOneWidget);
    expect(find.text('Wholesale prices'), findsOneWidget);
    expect(find.text('Jobs (PSC)'), findsOneWidget);
    // Out of reach of a test, as of a phone abroad: not reached, not quiet.
    expect(find.text('Not reached yet'), findsNWidgets(4));
    expect(find.text('Never answered'), findsNothing);
    expect(find.text('Paused for now'), findsOneWidget);
  });

  group('a source that needs a look', () {
    Future<void> ran(String source, {Duration? ago, String? error}) {
      final now = DateTime.now();
      return database.saveSetting(
        'source.$source',
        jsonEncode({
          'lastRun': now.toIso8601String(),
          if (ago != null) 'lastSuccess': now.subtract(ago).toIso8601String(),
          'lastError': error,
        }),
      );
    }

    testWidgets('comes before those that are fine, and says what is wrong in '
        'plain words', (tester) async {
      await tester.runAsync(() async {
        await ran('ceypetco', ago: const Duration(minutes: 5));
        await ran('cbsl', ago: const Duration(hours: 5), error: 'HTTP 403');
        await ran('harti', ago: const Duration(days: 3), error: 'HTTP 503');
      });
      await openSources(tester);

      final quiet = tester.getTopLeft(find.text('Wholesale prices')).dy;
      final failed = tester.getTopLeft(find.text('US dollar')).dy;
      final fine = tester.getTopLeft(find.text('Fuel prices')).dy;
      expect(quiet, lessThan(failed));
      expect(failed, lessThan(fine));

      final since = DateTime.now().subtract(const Duration(days: 3));
      expect(
        find.text('No answer since ${longDate(since, today: DateTime.now())}'),
        findsOneWidget,
      );
      expect(find.text('The last try failed'), findsOneWidget);
    });

    testWidgets('says why once tapped, and rings on the radar', (tester) async {
      await tester.runAsync(
        () => ran('harti', ago: const Duration(days: 3), error: 'HTTP 503'),
      );
      await openSources(tester);
      RadarScope radar() => tester.widget(find.byType(RadarScope));
      expect(find.text('HTTP 503'), findsNothing);
      expect(radar().picked, isNull);

      await tester.tap(find.text('Wholesale prices'));
      await tester.pumpAndSettle();
      expect(find.text('HTTP 503'), findsOneWidget);
      expect(radar().blips[radar().picked!].distance, 1);

      await tester.tap(find.text('Wholesale prices'));
      await tester.pumpAndSettle();
      expect(find.text('HTTP 503'), findsNothing);
      expect(radar().picked, isNull);
    });
  });

  testWidgets('a source not read yet is a grey blip at the edge', (
    tester,
  ) async {
    await openSources(tester);
    expect(find.text('Not checked yet'), findsWidgets);

    final radar = tester.widget<RadarScope>(find.byType(RadarScope));
    expect(
      {for (final blip in radar.blips) (blip.distance, blip.color)},
      {(1.0, AppTheme.light.colorScheme.outline)},
    );
  });

  testWidgets('a source read ahead of a slow clock sits by the centre', (
    tester,
  ) async {
    final ahead = DateTime.now().add(const Duration(hours: 2));
    await tester.runAsync(
      () => database.saveSetting(
        'source.harti',
        jsonEncode({
          'lastRun': ahead.toIso8601String(),
          'lastSuccess': ahead.toIso8601String(),
        }),
      ),
    );
    await openSources(tester);
    await tester.tap(find.text('Wholesale prices'));
    await tester.pumpAndSettle();

    final radar = tester.widget<RadarScope>(find.byType(RadarScope));
    expect(radar.blips[radar.picked!].distance, 0.2);
  });

  testWidgets('About says who makes the app, and opens its code and privacy '
      'policy', (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(
      RepositoryProvider.value(
        value: AppInfo(read: () async => '0.1.0 (1)'),
        child: MaterialApp(
          theme: AppTheme.light,
          home: AboutPage(
            open: (link) async {
              opened.add(link);
              return true;
            },
          ),
        ),
      ),
    );

    await tester.pump();
    expect(find.text('Version 0.1.0 (1)'), findsOneWidget);
    expect(
      find.textContaining('not affiliated with the Government of Sri Lanka'),
      findsOneWidget,
    );

    await tester.tap(find.text('Source code'));
    await tester.tap(find.text('Privacy policy'));
    expect(opened, [
      Uri.parse('https://github.com/shipknot/lanka-radar'),
      Uri.parse('https://shipknot.github.io/lanka-radar/privacy/'),
    ]);
  });
}
