import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/features/pdf/view/pdf_page.dart';

import '../../../helpers/fake_branch.dart';

void main() {
  late AppDatabase database;

  /// What the site sends, one per download asked for.
  late List<StreamController<List<int>>> downloads;

  setUp(() {
    database = memoryDatabase();
    downloads = [];
  });
  tearDown(() => database.close());

  Future<void> open(WidgetTester tester) async {
    final store = PdfStore(
      database: database,
      client: MockClient.streaming((request, body) async {
        downloads.add(StreamController());
        return http.StreamedResponse(
          downloads.last.stream,
          200,
          contentLength: 1024 * 1024,
        );
      }),
      folder: () async => Directory.systemTemp,
    );
    await tester.pumpWidget(
      RepositoryProvider.value(
        value: store,
        child: const MaterialApp(
          home: PdfPage(url: 'https://a.pdf', title: 'A gazette'),
        ),
      ),
    );
    await turn(tester);
  }

  double? ring(WidgetTester tester) => tester
      .widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator))
      .value;

  testWidgets('a download says how much has come', (tester) async {
    await open(tester);
    expect(ring(tester), isNull);

    downloads.single.add(Uint8List(256 * 1024));
    await turn(tester);

    expect(ring(tester), .25);
    expect(find.text('256 KB of 1.0 MB'), findsOneWidget);

    unawaited(downloads.single.close());
    await turn(tester);
  });

  testWidgets('trying again after a failure starts over', (tester) async {
    await open(tester);
    downloads.single.add(Uint8List(256 * 1024)); // Not a PDF.
    unawaited(downloads.single.close());
    await turn(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text("Couldn't download it"), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await turn(tester);

    expect(downloads, hasLength(2));
    expect(ring(tester), isNull);
    expect(find.textContaining('256 KB'), findsNothing);

    unawaited(downloads.last.close());
    await turn(tester);
  });
}

/// Lets the database and the download answer, then the page catch up.
Future<void> turn(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}
