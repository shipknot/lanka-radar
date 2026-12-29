import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/features/pdf/view/offline_pdfs_page.dart';

import '../../../helpers/fake_branch.dart';

void main() {
  late AppDatabase database;
  late Directory folder;

  setUp(() {
    database = memoryDatabase();
    folder = Directory.systemTemp.createTempSync('lanka-radar-pdfs');
  });
  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var round = 0; round < 3; round++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  Future<void> keep(
    WidgetTester tester,
    String title, {
    required int bytes,
    bool saved = false,
  }) => tester.runAsync(
    () => database.savePdf(
      PdfRow(
        url: 'https://example.com/$title.pdf',
        file: '$title.pdf',
        title: title,
        bytes: bytes,
        openedAt: DateTime(2026, 10, 16),
        saved: saved,
      ),
    ),
  );

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      RepositoryProvider.value(
        value: PdfStore(database: database, folder: () async => folder),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const OfflinePdfsPage(),
        ),
      ),
    );
    await settle(tester);
  }

  /// Lets the database's stream close before the test ends.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('with none kept, it says how they get here', (tester) async {
    await open(tester);

    expect(find.text('No PDFs yet'), findsOneWidget);
    expect(find.textContaining('to read offline'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);
    await leave(tester);
  });

  testWidgets('lists each with its size and day, and the space they take', (
    tester,
  ) async {
    await keep(tester, 'Fuel prices', bytes: 300 * 1024);
    await keep(tester, 'Exam notice', bytes: 1024 * 1024);
    await open(tester);

    expect(find.text('2 PDFs'), findsOneWidget);
    expect(find.text('1.3 MB'), findsOneWidget);
    expect(find.text('Fuel prices'), findsOneWidget);
    expect(find.textContaining('Opened 16 Oct'), findsNWidgets(2));
    expect(find.textContaining('300 KB'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('one saved stays when the rest are cleared', (tester) async {
    await keep(tester, 'Fuel prices', bytes: 300 * 1024);
    await keep(tester, 'Exam notice', bytes: 1024 * 1024);
    await open(tester);

    final row = find.ancestor(
      of: find.text('Exam notice'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: row.last, matching: find.byTooltip('Save')),
    );
    await settle(tester);
    expect(find.byTooltip('Saved'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await settle(tester);

    expect(find.text('Fuel prices'), findsNothing);
    expect(find.text('Exam notice'), findsOneWidget);
    expect(find.text('1 PDF'), findsOneWidget);
    // Nothing left to clear.
    expect(find.text('Clear'), findsNothing);
    await leave(tester);
  });
}
