import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';
import 'package:lanka_radar/features/home/notice_rows.dart';

import '../../helpers/fake_branch.dart';

FeedItem gazette(String id, String published, {String? group}) =>
    FeedItem.fromJson(item(id, published, group: group));

FeedItem post(String id, String week, {String? closes, int page = 4}) =>
    FeedItem.fromJson(
      notice(id, week, headline: 'Post of $id', closes: closes, page: page),
    );

JobGazette waiting(int month, int day) => JobGazette(
  week: DateTime(2026, month, day),
  links: const {'pdf_si': 'https://x/S.pdf'},
);

JobGazette english(int month, int day) => JobGazette(
  week: DateTime(2026, month, day),
  links: const {'pdf_si': 'https://x/S.pdf', 'pdf_en': 'https://x/E.pdf'},
);

String describe(NoticeRow row) => switch (row) {
  ClosingRow(:final item) => 'closing ${item.id}',
  LatestRow() => 'latest',
  MonthRow(:final month) => 'month ${month.month}',
  ItemRow(:final item) => item.id,
  GazetteRow(:final gazette) => 'gazette ${gazette.week.day}',
  RoutineRow(:final month, :final items) =>
    'routine ${month.month} ${items.map((item) => item.id).join(',')}',
};

void main() {
  final today = DateTime(2026, 10, 14);

  List<String> rows(
    List<FeedItem> items, {
    List<JobGazette> gazettes = const [],
    int? openAtMost,
  }) => [
    for (final row in noticeRows(
      items,
      today: today,
      gazettes: gazettes,
      openAtMost: openAtMost,
    ))
      describe(row),
  ];

  test('a heading comes where the month changes, and the routine notices of a '
      'month in one row at its end', () {
    expect(
      rows([
        gazette('e3', '2026-10-14', group: 'elections'),
        gazette('labour', '2026-10-13', group: 'labour'),
        gazette('e2', '2026-10-13', group: 'elections'),
        gazette('order', '2026-10-01'),
        gazette('e1', '2026-09-30', group: 'elections'),
        gazette('july', '2026-07-02'),
      ]),
      [
        'labour',
        'order',
        'routine 10 e3,e2',
        'month 9',
        'routine 9 e1',
        'month 7',
        'july',
      ],
    );
  });

  test('an election being called is no routine notice', () {
    final called = FeedItem.fromJson(
      item(
        'called',
        '2026-10-13',
        group: 'elections',
        headline: 'Provincial Councils Elections - Notice of Nominations',
      ),
    );

    expect(rows([gazette('seat', '2026-10-14', group: 'elections'), called]), [
      'called',
      'routine 10 seat',
    ]);
  });

  test('what is still open comes first, soonest first, and only once', () {
    expect(
      rows([
        gazette('order', '2026-10-12'),
        post('later', '2026-10-09', closes: '2026-11-20'),
        post('soon', '2026-10-02', closes: '2026-10-23'),
        post('last day', '2026-09-25', closes: '2026-10-14'),
        post('closed', '2026-09-25', closes: '2026-10-13'),
      ]),
      [
        'closing last day',
        'soon',
        'later',
        'latest',
        'order',
        'month 9',
        'closed',
      ],
    );
  });

  test('a short list of those open leaves the rest at their place', () {
    expect(
      rows([
        gazette('order', '2026-10-12'),
        post('later', '2026-10-09', closes: '2026-11-20'),
        post('soon', '2026-10-02', closes: '2026-10-23'),
      ], openAtMost: 1),
      ['closing soon', 'latest', 'order', 'later'],
    );
  });

  test('of two that close on a day the newer is first', () {
    expect(
      rows([
        post('newer', '2026-10-09', closes: '2026-10-23'),
        post('older', '2026-10-02', closes: '2026-10-23'),
      ]),
      ['closing newer', 'older'],
    );
  });

  test('a job gazette without its English one is told of at its place, until '
      'an English one is out', () {
    expect(
      rows(
        [
          gazette('order', '2026-10-12'),
          gazette('same day', '2026-10-09'),
          gazette('september', '2026-09-28'),
        ],
        gazettes: [
          waiting(10, 9),
          waiting(10, 2),
          english(9, 25),
          waiting(9, 18),
        ],
      ),
      ['order', 'gazette 9', 'same day', 'gazette 2', 'month 9', 'september'],
    );
    expect(rows([], gazettes: [waiting(10, 9)]), ['gazette 9']);
    expect(
      rows(
        [gazette('order', '2026-10-12')],
        gazettes: [JobGazette(week: DateTime(2026, 10, 9))],
      ),
      ['order'],
      reason: 'nothing is out yet',
    );
  });

  test('it is told of on the day it was put up, days after its date', () {
    JobGazette putUp(int week, DateTime out) => JobGazette(
      week: DateTime(2026, 10, week),
      links: {
        'pdf_si': 'https://x/S_${out.millisecondsSinceEpoch ~/ 1000}.pdf',
      },
    );

    expect(
      rows(
        [
          gazette('order', '2026-10-13'),
          gazette('older', '2026-10-10'),
          gazette('oldest', '2026-10-01'),
        ],
        gazettes: [
          // The second came out after the first.
          putUp(9, DateTime(2026, 10, 9, 17)),
          putUp(2, DateTime(2026, 10, 12, 11, 40)),
        ],
      ),
      ['order', 'gazette 2', 'older', 'gazette 9', 'oldest'],
    );
  });

  test('every topic is under one pill, one the app does not know under '
      'Official', () {
    for (final (topic, filter) in [
      ('jobs', NoticeFilter.jobs),
      ('exams', NoticeFilter.exams),
      ('prices', NoticeFilter.prices),
      ('rates', NoticeFilter.prices),
      ('gazettes', NoticeFilter.official),
      ('floods', NoticeFilter.official),
    ]) {
      expect(NoticeFilter.values.where((it) => it.lists(topic)), [
        NoticeFilter.forYou,
        filter,
      ], reason: topic);
    }
  });
}
