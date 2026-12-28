import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/app_info.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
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

    // As with Android's "Remove animations": the radar stands still.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      RepositoryProvider.value(
        value: phone,
        child: MaterialApp(theme: AppTheme.light, home: const SourcesPage()),
      ),
    );
    await settle(tester);

    expect(find.text('Read by GitHub'), findsOneWidget);
    expect(find.text('Gazettes'), findsOneWidget);
    expect(find.textContaining('Last run'), findsOneWidget);
    expect(find.text('Read by this phone'), findsOneWidget);
    expect(find.text('Fuel prices'), findsOneWidget);
    expect(find.text('Market prices'), findsOneWidget);
    expect(find.text('Wholesale prices'), findsOneWidget);
    expect(find.text('Jobs (PSC)'), findsOneWidget);
    // Out of reach of a test, as of a phone abroad: not reached, not quiet.
    expect(find.textContaining('Not reached yet'), findsNWidgets(4));
    expect(find.textContaining('Never answered'), findsNothing);
    expect(find.textContaining('Last try failed'), findsNWidgets(4));
    expect(find.text('Paused'), findsOneWidget);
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
