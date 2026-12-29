import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/titles/councils.dart';

/// What Notices lists, picked with the pills on top of it.
enum NoticeFilter {
  forYou('For you', 'No notices yet. New ones show up here.'),
  jobs('Jobs', 'No jobs yet. New ones show up here.'),
  exams('Exams', 'No exam notices yet. New ones show up here.'),
  prices('Prices', 'No price orders yet. New ones show up here.'),
  official('Official', 'No gazettes yet. New ones show up here.');

  const NoticeFilter(this.label, this.empty);

  final String label;

  /// What the list says while it has nothing.
  final String empty;

  /// Whether items of [topic] are listed. For you goes by the topics picked,
  /// so it has them all here; Official takes any topic that has no pill.
  bool lists(String topic) => switch (this) {
    forYou => true,
    jobs => topic == 'jobs',
    exams => topic == 'exams',
    prices => topic == 'prices' || topic == 'rates',
    official => ![jobs, exams, prices].any((other) => other.lists(topic)),
  };
}

/// Election notices about seats and registers: most gazettes, so they fold
/// away. One that calls an election is news.
bool isElectionNotice(FeedItem item) =>
    item.topic == 'gazettes' &&
    item.data['group'] == 'elections' &&
    !callsElection(item);

/// A row of the Notices list.
sealed class NoticeRow extends Equatable {
  const NoticeRow();

  @override
  List<Object?> get props => const [];
}

/// The open job or exam that closes first.
final class ClosingRow extends NoticeRow {
  const ClosingRow(this.item);

  final FeedItem item;

  @override
  List<Object?> get props => [item];
}

/// The heading over the rest, once those still open are above it.
final class LatestRow extends NoticeRow {
  const LatestRow();
}

/// A heading where the month changes.
final class MonthRow extends NoticeRow {
  const MonthRow(this.month);

  final DateTime month;

  @override
  List<Object?> get props => [month];
}

final class ItemRow extends NoticeRow {
  const ItemRow(this.item);

  final FeedItem item;

  @override
  List<Object?> get props => [item];
}

/// A job gazette that is out, but not in English yet.
final class GazetteRow extends NoticeRow {
  const GazetteRow(this.gazette);

  final JobGazette gazette;

  @override
  List<Object?> get props => [gazette];
}

/// A month's election and local council notices folded into one row, at the
/// end of the month's.
final class RoutineRow extends NoticeRow {
  const RoutineRow(this.month, this.items);

  final DateTime month;

  /// Newest first.
  final List<FeedItem> items;

  @override
  List<Object?> get props => [month, items];
}

/// The Notices list for [items] (newest first): the jobs and exams still open
/// on [today], the one that closes first in front, then everything else by its
/// date. [openAtMost] keeps the list of open ones short: the others stay with
/// the rest. [gazettes] (newest first) are the job gazettes to tell about.
List<NoticeRow> noticeRows(
  List<FeedItem> items, {
  required DateTime today,
  List<JobGazette> gazettes = const [],
  int? openAtMost,
}) {
  final open = applicationsClosing(items, today);
  final first = open.take(openAtMost ?? open.length).toList();
  final above = Set<FeedItem>.identity()..addAll(first);
  final latest = _byDate(
    [
      for (final item in items)
        if (!above.contains(item)) item,
    ],
    // From the first English one on, a gazette's notices are in the list.
    [
      for (final gazette in gazettes.takeWhile((it) => !it.inEnglish))
        if (gazette.links.isNotEmpty) gazette,
    ]..sort((a, b) => b.out.compareTo(a.out)),
  );
  return [
    for (final (index, item) in first.indexed)
      index == 0 ? ClosingRow(item) : ItemRow(item),
    if (first.isNotEmpty && latest.isNotEmpty) const LatestRow(),
    ...latest,
  ];
}

/// [items] and [gazettes] under their months, each month's routine notices
/// last.
List<NoticeRow> _byDate(List<FeedItem> items, List<JobGazette> gazettes) {
  final rows = <NoticeRow>[];
  final routine = <FeedItem>[];
  var told = 0;
  DateTime? month;

  void endMonth() {
    if (routine.isNotEmpty) {
      rows.add(RoutineRow(month!, [...routine]));
      routine.clear();
    }
  }

  void enter(DateTime day) {
    final next = DateTime(day.year, day.month);
    if (month != null && month != next) {
      endMonth();
      rows.add(MonthRow(next));
    }
    month = next;
  }

  void tellGazettes({DateTime? from}) {
    while (told < gazettes.length &&
        (from == null || daysBetween(from, gazettes[told].out) >= 0)) {
      final gazette = gazettes[told++];
      enter(gazette.out);
      rows.add(GazetteRow(gazette));
    }
  }

  for (final item in items) {
    tellGazettes(from: item.published);
    enter(item.published);
    if (isElectionNotice(item)) {
      routine.add(item);
    } else {
      rows.add(ItemRow(item));
    }
  }
  tellGazettes();
  endMonth();
  return rows;
}
