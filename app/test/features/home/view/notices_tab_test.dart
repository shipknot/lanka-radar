import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/core/sharing.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/notice_rows.dart';
import 'package:lanka_radar/features/home/view/notices_tab.dart';
import 'package:lanka_radar/features/pdf/view/pdf_page.dart';

import '../../../helpers/fake_branch.dart';
import '../../../helpers/fake_sharing.dart';

/// The home state, without a feed behind it.
class _Home extends Cubit<HomeState> implements HomeCubit {
  _Home(super.initialState);

  @override
  void showNotices(NoticeFilter filter) =>
      emit(state.copyWith(notices: filter));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase database;
  late Directory folder;
  late FakeSharing sharing;
  final now = DateTime.now();

  DateTime inDays(int days) => DateTime(now.year, now.month, now.day + days);

  FeedItem vacancy(String post, {required int closesIn}) => FeedItem.fromJson(
    notice(
      'weekly-$post',
      isoDay(inDays(-10)),
      headline: 'Recruitment to the Post of $post',
      closes: isoDay(inDays(closesIn)),
    ),
  );

  FeedItem park(String day) =>
      FeedItem.fromJson(item('park', day, headline: 'A national park'));

  FeedItem election(String id, String day) =>
      FeedItem.fromJson(item(id, day, group: 'elections', headline: id));

  setUp(() {
    database = memoryDatabase();
    folder = Directory.systemTemp.createTempSync('lanka-radar-pdfs');
    sharing = FakeSharing();
  });

  tearDown(() async {
    await database.close();
    folder.deleteSync(recursive: true);
  });

  Future<void> show(WidgetTester tester, HomeState state) async {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final home = _Home(state);
    addTearDown(home.close);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<Sharing>.value(value: sharing),
          RepositoryProvider.value(
            value: PdfStore(
              database: database,
              client: MockClient((request) async => http.Response('', 404)),
              folder: () async => folder,
            ),
          ),
        ],
        child: BlocProvider<HomeCubit>.value(
          value: home,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: NoticesTab()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('what closes first is on a card, those after it under it', (
    tester,
  ) async {
    await show(
      tester,
      HomeState(
        items: [
          park(isoDay(inDays(-1))),
          for (final (post, days) in [
            ('Cook', 30),
            ('Driver', 4),
            ('Clerk', 9),
            ('Nurse', 12),
            ('Gardener', 40),
          ])
            vacancy(post, closesIn: days),
        ],
      ),
    );

    expect(find.text('Apply by ${fullDay(inDays(4))}'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('4 days left')), findsOneWidget);
    expect(find.text('Driver'), findsOneWidget);
    expect(top(tester, 'Clerk'), greaterThan(top(tester, 'Driver')));
    expect(top(tester, 'Nurse'), greaterThan(top(tester, 'Clerk')));
    expect(top(tester, 'Cook'), greaterThan(top(tester, 'Nurse')));
    expect(top(tester, 'Latest'), greaterThan(top(tester, 'Cook')));
    // For you keeps to a few; the last stays at its place.
    expect(
      top(tester, 'Gardener'),
      greaterThan(top(tester, 'A national park')),
    );

    await tester.longPress(find.text('Driver'));
    expect(sharing.shared.single, startsWith('Driver\n'));

    await tester.tap(find.text('Jobs'));
    await tester.pumpAndSettle();
    expect(find.text('A national park'), findsNothing);
    expect(top(tester, 'Gardener'), greaterThan(top(tester, 'Cook')));
    expect(find.text('Latest'), findsNothing);
  });

  testWidgets('a job gazette opens in a language that is out, asked for when '
      'there are two', (tester) async {
    await show(
      tester,
      HomeState(
        items: const [],
        nowCard: NowData(
          jobGazettes: [
            JobGazette(
              week: DateTime(now.year, 2, 13),
              links: const {'pdf_si': 'https://x/new.pdf'},
            ),
            JobGazette(
              week: DateTime(now.year, 2, 6),
              links: const {
                'pdf_si': 'https://x/S.pdf',
                'pdf_ta': 'https://x/T.pdf',
              },
            ),
          ],
        ),
      ),
    );
    String opened() => tester.widget<PdfPage>(find.byType(PdfPage)).url;
    Future<void> settle() async {
      // The download ends on the real clock.
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    expect(find.text('In Sinhala, English comes later'), findsOneWidget);
    await tester.tap(find.text('13 February job gazette is out'));
    await settle();
    expect(opened(), 'https://x/new.pdf');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      find.text('In Sinhala and Tamil, English comes later'),
      findsOneWidget,
    );
    await tester.tap(find.text('6 February job gazette is out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamil'));
    await settle();
    expect(opened(), 'https://x/T.pdf');
    await tester.pageBack();
    await tester.pumpAndSettle();

    // It is about jobs.
    await tester.tap(find.text('Exams'));
    await tester.pumpAndSettle();
    expect(find.textContaining('job gazette'), findsNothing);
    expect(find.text(NoticeFilter.exams.empty), findsOneWidget);
  });

  testWidgets('a month of routine notices opens in place, saying how many '
      'are new', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(
      tester,
      HomeState(
        newSince: DateTime(2026, 9, 29),
        items: [
          FeedItem(
            id: 'new',
            source: 'gazettes',
            topic: 'gazettes',
            headlineEn: 'Vacancy in Aranayake',
            published: DateTime(2026, 9, 30),
            data: const {'group': 'elections'},
            firstSeen: DateTime(2026, 9, 30),
          ),
          election('Vacancy in Udapalatha', '2026-09-28'),
          park('2026-09-20'),
        ],
      ),
    );

    expect(find.text('Elections and local councils, 1 new'), findsOneWidget);
    expect(find.text('Vacancy in Udapalatha'), findsNothing);
    final fold = find.text('2 routine official notices');
    expect(
      top(tester, 'A national park'),
      lessThan(tester.getTopLeft(fold).dy),
    );
    expect(tester.getSemantics(fold), isSemantics(isExpanded: false));

    await tester.tap(fold);
    await tester.pumpAndSettle();
    expect(find.text('Vacancy in Aranayake'), findsOneWidget);
    expect(find.text('Vacancy in Udapalatha'), findsOneWidget);
    expect(tester.getSemantics(fold), isSemantics(isExpanded: true));

    await tester.tap(fold);
    await tester.pumpAndSettle();
    expect(find.text('Vacancy in Udapalatha'), findsNothing);
    semantics.dispose();
  });

  testWidgets('another pill starts at the top', (tester) async {
    await show(
      tester,
      HomeState(
        items: [
          for (var index = 0; index < 60; index++)
            FeedItem.fromJson(
              item('exam-$index', '2026-09-28', topic: 'exams'),
            ),
        ],
      ),
    );
    final list = tester.state<ScrollableState>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.drag(find.byType(NoticesTab), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Exams').hitTestable(), findsNothing);

    // The pills come back on the way up.
    await tester.drag(find.byType(NoticesTab), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(list.position.pixels, greaterThan(400));
    await tester.tap(find.text('Exams'));
    await tester.pumpAndSettle();
    expect(list.position.pixels, 0);
  });

  testWidgets('says when the notices could not be fetched', (tester) async {
    await show(tester, const HomeState(items: [], failed: true));

    expect(find.textContaining("Couldn't get the notices"), findsOneWidget);
  });
}
