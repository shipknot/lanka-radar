import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/calendar.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/core/sharing.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/pdf/view/pdf_page.dart';

import '../../../helpers/fake_branch.dart';
import '../../../helpers/fake_sharing.dart';

// Tamil text built from code points, so this file stays plain ASCII.
final tamil = String.fromCharCodes([0x0B9A, 0x0BC1, 0x0B99, 0x0BCD, 0x0B95]);

const page = 'https://documents.gov.lk/web/extra_gazettes';
const english = 'https://documents.gov.lk/e.pdf';
const tamilPdf = 'https://documents.gov.lk/t.pdf';
const sinhala = 'https://documents.gov.lk/s.pdf';

FeedItem fuelRevision({Map<String, String>? links}) => FeedItem(
  id: 'gazette-2504-03',
  source: 'gazettes',
  topic: 'prices',
  issuer: 'Ministry of Energy',
  headlineEn: 'Ministry of Energy - Revise the Fuel Price',
  headlineTa: tamil,
  published: DateTime(2026, 8, 31),
  effective: DateTime(2026, 9, 1),
  keyNumbers: const [
    KeyNumber(
      label: 'Lanka Petrol 92 Octane',
      value: 399,
      unit: 'LKR',
      previous: 414,
    ),
  ],
  links:
      links ??
      const {
        'page': page,
        'pdf_en': english,
        'pdf_ta': tamilPdf,
        'pdf_si': sinhala,
      },
  data: const {'number': '2504/03'},
);

void main() {
  late List<Uri> opened;
  late List<CalendarEvent> added;
  late bool hasCalendar;
  late FakeSharing sharing;
  late AppDatabase database;
  late Directory folder;

  setUp(() {
    hasCalendar = true;
    sharing = FakeSharing();
    database = memoryDatabase();
    folder = Directory.systemTemp.createTempSync('lanka-radar-pdfs');
  });

  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<void> show(WidgetTester tester, FeedItem item) async {
    opened = [];
    added = [];
    // Nothing downloads here: the viewer says so and offers the browser.
    final store = PdfStore(
      database: database,
      client: MockClient((request) async => http.Response('', 404)),
      folder: () async => folder,
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider.value(value: store),
          RepositoryProvider<Sharing>.value(value: sharing),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ItemPage(
            item: item,
            open: (link) async {
              opened.add(link);
              return true;
            },
            addToCalendar: (event) async {
              added.add(event);
              return hasCalendar;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The notice of a post whose applications close [days] from today.
  FeedItem vacancy(int days) {
    final now = DateTime.now();
    return FeedItem(
      id: 'weekly-2518-0f2c19aa',
      source: 'weekly',
      topic: 'jobs',
      issuer: 'Department of Fisheries and Aquatic Resources',
      headlineEn: 'Recruitment to the Post of Marine Engineer - 2026',
      published: DateTime(now.year, now.month, now.day - 20),
      links: const {'page': page, 'pdf_en': english, 'pdf_si': sinhala},
      data: {
        'number': '2518',
        'page': 9,
        'closes': isoDay(DateTime(now.year, now.month, now.day + days)),
      },
    );
  }

  /// Opens the PDF at [button] and lets the download finish, whose stream ends
  /// on the real clock.
  Future<void> openPdf(WidgetTester tester, String button) async {
    await tester.tap(find.text(button));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  testWidgets('says what it is in plain words, then the official titles, the '
      'prices and who published it', (tester) async {
    await show(tester, fuelRevision());

    expect(find.text('Fuel prices'), findsOneWidget);
    expect(find.text('Petrol 92 down to Rs 399'), findsOneWidget);
    expect(find.text('Revise the Fuel Price'), findsOneWidget);
    expect(find.text(tamil), findsOneWidget);
    expect(find.text('Petrol 92'), findsOneWidget);
    expect(find.text('399'), findsOneWidget);
    expect(find.text('was 414'), findsOneWidget);
    expect(find.text('-15'), findsOneWidget);
    for (final (name, fact) in [
      ('From', 'Ministry of Energy'),
      ('Published', '31 August'),
      ('Gazette', '2504/03'),
      ('Applies from', '1 September'),
    ]) {
      expect(find.text(name), findsOneWidget);
      expect(find.text(fact), findsOneWidget);
    }
    expect(find.text('Add to calendar'), findsNothing);
  });

  testWidgets('an official title that is plain already is said once', (
    tester,
  ) async {
    await show(
      tester,
      FeedItem(
        id: 'gazette-2510-20',
        source: 'gazettes',
        topic: 'gazettes',
        headlineEn: 'A NATIONAL PARK',
        published: DateTime(2026, 10, 12),
      ),
    );

    expect(find.text('A National Park'), findsOneWidget);
  });

  testWidgets('is shared from the top bar', (tester) async {
    await show(tester, fuelRevision());

    await tester.tap(find.byTooltip('Share'));

    expect(sharing.shared.single, startsWith('Petrol 92 down to Rs 399\n'));
  });

  testWidgets('an open vacancy says how long is left, and goes in the '
      'calendar', (tester) async {
    final item = vacancy(4);
    await show(tester, item);

    expect(find.text('Marine Engineer'), findsOneWidget);
    expect(find.text('2518, page 9'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Apply by ${fullDay(item.closes!)}'), findsOneWidget);

    await tester.tap(find.text('Add to calendar'));
    await tester.pumpAndSettle();
    expect(added, [
      CalendarEvent(
        title: 'Applications close: Marine Engineer',
        first: item.closes!,
        last: item.closes!,
        description: 'Department of Fisheries and Aquatic Resources',
      ),
    ]);
    expect(find.text('No calendar app found'), findsNothing);

    hasCalendar = false;
    await tester.tap(find.text('Add to calendar'));
    await tester.pumpAndSettle();
    expect(find.text('No calendar app found'), findsOneWidget);
  });

  testWidgets('on the last day it says so, and after it that it closed', (
    tester,
  ) async {
    await show(tester, vacancy(0));
    expect(find.text('Last day'), findsOneWidget);
    expect(find.text('Apply today'), findsOneWidget);

    final closed = vacancy(-1);
    await show(tester, closed);
    expect(find.text('Closed'), findsOneWidget);
    expect(
      find.text(longDate(closed.closes!, today: DateTime.now())),
      findsOneWidget,
    );
    expect(find.text('Add to calendar'), findsNothing);
  });

  testWidgets('a gas list has every district, with the change where only some '
      'moved', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FeedItem list(List<num> colomboBefore) => FeedItem(
      id: 'gas-laugfs-2026-11-18',
      source: 'laugfs',
      topic: 'prices',
      issuer: 'Laugfs Gas',
      headlineEn: 'Laugfs gas prices from 18 Nov 2026',
      published: DateTime(2026, 11, 18),
      keyNumbers: [
        KeyNumber(
          label: '12.5 kg',
          value: 5995,
          unit: 'LKR',
          previous: colomboBefore.first.toDouble(),
        ),
      ],
      data: {
        'sizes': ['12.5 kg', '5 kg'],
        'districts': {
          'Colombo': [5995, 2398],
          'Jaffna': [6366, 2621],
        },
        'before': {
          'Colombo': colomboBefore,
          'Jaffna': [6340, 2600],
        },
      },
    );

    await show(tester, list([5995, 2398]));
    expect(find.text('12.5 kg by district'), findsOneWidget);
    expect(find.text('Jaffna'), findsOneWidget);
    expect(find.text('6,366'), findsOneWidget);
    expect(find.text('+26'), findsOneWidget);

    // When all did, Colombo's change above says it.
    await show(tester, list([5969, 2380]));
    expect(find.text('+26'), findsOneWidget);
    expect(find.text('was 5,969'), findsOneWidget);
  });

  testWidgets('offers the English and Tamil PDFs, not the Sinhala one, and '
      'opens them in the app', (tester) async {
    await show(tester, fuelRevision());

    expect(find.text('English PDF'), findsOneWidget);
    expect(find.text('Tamil PDF'), findsOneWidget);
    expect(find.text('Sinhala PDF'), findsNothing);

    await tester.tap(find.text('Official page'));
    expect(opened, [Uri.parse(page)]);

    await openPdf(tester, 'Tamil PDF');
    final viewer = tester.widget<PdfPage>(find.byType(PdfPage));
    expect(viewer.url, tamilPdf);
    expect(viewer.page, 1);
    expect(find.text("Couldn't download it"), findsOneWidget);

    await tester.tap(find.text('Open in the browser'));
    await tester.pump();
    expect(opened.last, Uri.parse(tamilPdf));
  });

  testWidgets('a weekly notice says when it closes, and its English PDF '
      'opens at its page', (tester) async {
    await show(
      tester,
      FeedItem(
        id: 'weekly-2510-0f2c19aa',
        source: 'weekly',
        topic: 'exams',
        issuer: 'Sri Lanka Excise Department',
        headlineEn: 'Recruitment to the Post of Excise Guard Driver - 2026',
        published: DateTime(2026, 10, 9),
        links: const {'page': page, 'pdf_en': english, 'pdf_si': sinhala},
        data: const {'page': 35, 'closes': '2026-10-30'},
      ),
    );

    expect(find.text('30 October'), findsOneWidget);

    await openPdf(tester, 'English PDF');

    expect(tester.widget<PdfPage>(find.byType(PdfPage)).page, 35);
  });

  testWidgets('offers the Sinhala PDF when it is the only one', (tester) async {
    await show(
      tester,
      fuelRevision(links: const {'page': page, 'pdf_si': sinhala}),
    );

    expect(find.text('Sinhala PDF'), findsOneWidget);
    expect(find.text('English PDF'), findsNothing);
  });

  test('a price list item offers its image', () {
    final gas = FeedItem(
      id: 'gas-litro-2026-10-06',
      source: 'gas',
      topic: 'prices',
      headlineEn: 'Litro gas prices from 6 Oct 2026',
      published: DateTime(2026, 10, 6),
      links: const {
        'image': 'https://litro/list.webp',
        'page': 'https://litro',
      },
    );

    expect(ItemPage.buttonsFor(gas), [
      ('Price list', 'https://litro/list.webp'),
    ]);
  });
}
