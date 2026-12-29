import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/core/alerts/weekly_alerts.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/labels.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/notice_rows.dart'
    show isElectionNotice;
import 'package:lanka_radar/features/prices/price_book.dart';

/// Something Today tells.
sealed class TodayEntry extends Equatable {
  const TodayEntry();
}

/// A place without power now.
final class CutNow extends TodayEntry {
  const CutNow(this.cuts);

  final PlaceCuts cuts;

  @override
  List<Object?> get props => [cuts];
}

/// Load shedding to come at [places], and how many times [more] this week.
final class CutAhead extends TodayEntry {
  const CutAhead(this.cut, {required this.places, this.more = 0});

  final PlannedCut cut;
  final List<String> places;
  final int more;

  @override
  List<Object?> get props => [cut, places, more];
}

/// A price set anew, or a dollar that moved fast.
final class PriceChange extends TodayEntry {
  const PriceChange(this.line, {required this.page, this.others = const []});

  final PriceLine line;

  /// Where it is in Prices.
  final PricePage page;

  /// The names of the prices that changed with it.
  final List<String> others;

  double get change => line.move!.change!;

  @override
  List<Object?> get props => [line, page, others];
}

/// Applications for a job or an exam that close soon.
final class Closing extends TodayEntry {
  const Closing(this.item);

  final FeedItem item;

  @override
  List<Object?> get props => [item];
}

/// The applications closing soon that have no row of their own.
final class MoreClosing extends TodayEntry {
  const MoreClosing(this.count);

  final int count;

  @override
  List<Object?> get props => [count];
}

/// The next holiday, with the others in the same days off.
final class DaysOff extends TodayEntry {
  const DaysOff(this.holidays, {required this.first, this.length = 1});

  final List<HolidayNow> holidays;

  /// The first day off, which a weekend can bring before the holiday.
  final DateTime first;
  final int length;

  DateTime get day => holidays.first.day;

  @override
  List<Object?> get props => [holidays, first, length];
}

/// An exam that starts soon or is on.
final class ExamAhead extends TodayEntry {
  const ExamAhead(this.exam);

  final ExamDates exam;

  @override
  List<Object?> get props => [exam];
}

/// The new notices of one weekly gazette, which come by the dozen.
final class NewInGazette extends TodayEntry {
  const NewInGazette(this.week, {required this.jobs, required this.exams});

  /// The gazette's date.
  final DateTime week;
  final int jobs;
  final int exams;

  @override
  List<Object?> get props => [week, jobs, exams];
}

/// A notice, new or among the latest.
final class NoticeEntry extends TodayEntry {
  const NoticeEntry(this.item, {this.isNew = false});

  final FeedItem item;
  final bool isNew;

  @override
  List<Object?> get props => [item, isNew];
}

/// What Today tells: one thing large, then a handful of rows.
final class TodayPlan {
  const TodayPlan({
    required this.lead,
    required this.coming,
    required this.notices,
    required this.fresh,
    required this.quiet,
    required this.until,
  });

  /// Null while there is nothing to tell.
  final TodayEntry? lead;

  /// What else is on, changed or coming, what matters most first.
  final List<TodayEntry> coming;

  /// What else is new since the last visit, or the latest few when nothing is;
  /// newest first.
  final List<TodayEntry> notices;

  /// How many new ones there are besides the lead, with those there was no room
  /// for; 0 when [notices] are the latest few.
  final int fresh;

  /// Nothing came since the last visit, not even something told above.
  final bool quiet;

  /// When time alone changes the plan: a cut starts, ends or was last seen too
  /// long ago, or a new day begins.
  final DateTime until;
}

/// Rows under the lead, at most.
const _rows = 7;

/// Of them, always kept for notices.
const _noticeRows = 2;

/// The latest notices shown when none is new.
const _latest = 4;

/// Closing dates with a row of their own; the others are counted.
const _closingRows = 2;

/// How long a new price is news, counting the day it starts.
const _priceDays = 3;

/// A day off is worth leading with this many days before it.
const _dayOffDays = 3;

/// What closes, starts or is off within this many days is coming.
const _week = 7;

/// Works out what Today tells at [clock], a time on [prices]' day.
///
/// The lead is the first there is of: a power cut on now, a price set anew,
/// load shedding later today, the next closing date, days off or an exam about
/// to start, load shedding tomorrow, the newest notice. The rest are rows in
/// about the same order.
TodayPlan planToday(
  HomeState state,
  PriceBook prices, {
  required DateTime clock,
}) {
  final today = prices.today;
  final power = prices.now.power;
  final items = state.forYou ?? const <FeedItem>[];

  final cuts = _cutsNow(power, clock);
  final slots = _slotsAhead(power, clock, today);
  final changes = state.follows('prices')
      ? _priceChanges(prices, items)
      : const <PriceChange>[];
  final closing = [
    for (final item in applicationsClosing(items, today))
      if (daysBetween(today, item.closes!) <= _week) Closing(item),
  ];
  final daysOff = _nextDaysOff(prices.now.holidays, today);
  final exams = [
    for (final exam in upcomingExams(items, today))
      if (daysBetween(today, exam.first) <= _week) ExamAhead(exam),
  ];

  CutAhead? slotIn(int days) => switch (slots.firstOrNull) {
    final next? when daysBetween(today, next.cut.start) == days => next,
    _ => null,
  };
  final event = [
    ...cuts,
    ...changes,
    ?slotIn(0),
    ...closing,
    if (daysOff != null && daysBetween(today, daysOff.first) <= _dayOffDays)
      daysOff,
    ...exams.where((entry) => !entry.exam.first.isBefore(today)),
    ?slotIn(1),
  ].firstOrNull;

  final coming = [
    for (final entry in [
      ...cuts,
      ...changes,
      ..._byPlaces(event is CutAhead ? slots.skip(1) : slots),
      ..._closingEntries([
        for (final entry in closing)
          if (entry != event) entry,
      ]),
      ?daysOff,
      ...exams,
    ])
      if (entry != event) entry,
  ].take(_rows - _noticeRows).toList();

  final (:fresh, :latest) = _notices(
    items,
    isNew: state.isNew,
    told: [
      ?event,
      ...coming,
      // The ones without a row are in its count.
      if (coming.any((entry) => entry is MoreClosing)) ...closing,
    ],
  );
  final lead = event ?? fresh.firstOrNull ?? latest.firstOrNull;
  final others = [
    for (final entry in fresh)
      if (entry != lead) entry,
  ];
  final room = _rows - coming.length;
  return TodayPlan(
    lead: lead,
    coming: coming,
    notices: others.isNotEmpty
        ? others.take(room).toList()
        : latest
              .where((entry) => entry != lead)
              .take(math.min(room, _latest))
              .toList(),
    fresh: others.length,
    quiet:
        state.newSince != null &&
        !items.any((item) => state.isNew(item) && !isElectionNotice(item)),
    until: _nextChange(power, clock, today),
  );
}

/// The places without power at [clock]. What was read a while ago is judged
/// again: load shedding to come may have begun, and what was on may be over.
List<CutNow> _cutsNow(PowerNow? power, DateTime clock) => [
  for (final cuts in power?.places ?? const <PlaceCuts>[])
    if (_onAt(cuts, clock) case final on when on.isNotEmpty)
      CutNow(
        PlaceCuts(
          place: cuts.place,
          outages: on,
          off: _offSince(cuts, on.first, clock),
          checked: cuts.checked,
          group: cuts.group,
        ),
      ),
];

/// Since when [outage] has a place without power. Load shedding that began
/// after an earlier cut there was over has its own start.
OffSince _offSince(PlaceCuts cuts, Outage outage, DateTime clock) {
  final start = outage.start;
  final slot = outage.from;
  final apart = slot != null && (cuts.until?.isBefore(slot) ?? false);
  return (apart ? null : cuts.off) ??
      (at: start ?? clock, exact: start != null);
}

List<Outage> _onAt(PlaceCuts cuts, DateTime clock) {
  final begun = [
    for (final cut in cuts.ahead)
      if (cut.onAt(clock)) cut.asOutage,
  ];
  if (begun.isNotEmpty) {
    return begun;
  }
  final current = cuts.isCurrentAt(clock);
  return [
    for (final outage in cuts.outages)
      // Load shedding ends by the clock. Anything else is on until EDLCare
      // stops listing it or, once that wasn't asked for a while, until its end.
      if (current && outage.from == null ||
          (outage.end?.isAfter(clock) ?? false))
        outage,
  ];
}

/// This week's load shedding that hasn't begun, soonest first, each with the
/// places it is at.
List<CutAhead> _slotsAhead(PowerNow? power, DateTime clock, DateTime today) {
  final slots = <String, (PlannedCut, List<String>)>{};
  for (final (place, cut) in cutsAhead(power)) {
    if (cut.start.isAfter(clock) && daysBetween(today, cut.start) < _week) {
      slots.putIfAbsent(cut.id, () => (cut, [])).$2.add(place.name);
    }
  }
  return [
    for (final (cut, places) in slots.values) CutAhead(cut, places: places),
  ];
}

/// One entry for all of [slots] at the same places: the first, and how many
/// follow.
List<CutAhead> _byPlaces(Iterable<CutAhead> slots) {
  final byPlaces = <String, CutAhead>{};
  for (final slot in slots) {
    byPlaces.update(
      slot.places.join('\n'),
      (first) =>
          CutAhead(first.cut, places: first.places, more: first.more + 1),
      ifAbsent: () => slot,
    );
  }
  return byPlaces.values.toList();
}

/// The prices set anew in the last days: fuel first, then gas, then a dollar
/// that moved enough for the feed to say so.
List<PriceChange> _priceChanges(PriceBook book, List<FeedItem> items) {
  final today = book.today;
  bool isNews(DateTime day) => daysBetween(day, today) < _priceDays;
  bool moved(PriceLine? line) => (line?.move?.change ?? 0) != 0;
  bool changed(PriceLine? line) => moved(line) && isNews(line!.since);

  final fuels = book.fuel.where(changed);
  final laugfs = _laugfs(book, items);
  return [
    if (fuels.isNotEmpty)
      PriceChange(
        fuels.first,
        page: PricePage.fuel,
        others: [for (final line in fuels.skip(1)) line.name],
      ),
    if (changed(book.gas)) PriceChange(book.gas!, page: PricePage.gas),
    if (changed(laugfs)) PriceChange(laugfs!, page: PricePage.gas),
    if (moved(book.dollar) &&
        items.any((item) => item.topic == 'rates' && isNews(item.published)))
      PriceChange(book.dollar!, page: PricePage.dollar),
  ];
}

/// Laugfs's usual cylinder, which the book has no history for: only the price
/// before this one.
PriceLine? _laugfs(PriceBook book, List<FeedItem> items) {
  final list = book.laugfs;
  final since = list?.since;
  final price = list?.prices
      .where((price) => price.size == PriceBook.cylinder)
      .firstOrNull;
  if (since == null || price == null) {
    return null;
  }
  final points = [
    if (price.before case final before?)
      PricePoint(DateTime(since.year, since.month, since.day - 1), before),
    PricePoint(since, price.price),
  ];
  final notice = items.where((item) => item.source == 'laugfs').firstOrNull;
  return PriceLine(
    id: 'laugfs',
    name: 'Laugfs gas',
    unit: '${PriceBook.cylinder}, ${book.district}',
    icon: AppIcons.gas,
    points: points,
    steps: true,
    move: PriceMove.held(points, today: book.today),
    share: notice == null ? null : noticeShare(notice),
  );
}

List<TodayEntry> _closingEntries(List<Closing> closing) =>
    closing.length <= _closingRows
    ? closing
    : [
        ...closing.take(_closingRows - 1),
        MoreClosing(closing.length - _closingRows + 1),
      ];

/// The next holiday this week, with the long weekend it is in.
DaysOff? _nextDaysOff(List<HolidayNow> holidays, DateTime today) {
  final ahead = [
    for (final holiday in holidays)
      if (!holiday.day.isBefore(today)) holiday,
  ];
  final next = ahead.firstOrNull;
  if (next == null) {
    return null;
  }
  final weekend = longWeekends(
    ahead,
    today,
  ).where((weekend) => weekend.holidays.contains(next)).firstOrNull;
  final first = weekend?.first ?? next.day;
  return daysBetween(today, first) >= _week
      ? null
      : DaysOff(
          weekend?.holidays ?? [next],
          first: first,
          length: weekend?.length ?? 1,
        );
}

/// The notices that are new and the latest ones, newest first, without what is
/// [told] already, in a row or a count. Never election notices, which fold away
/// in Notices; a weekly gazette's new notices are one entry.
({List<TodayEntry> fresh, List<TodayEntry> latest}) _notices(
  List<FeedItem> items, {
  required bool Function(FeedItem) isNew,
  required List<TodayEntry> told,
}) {
  final known = {
    for (final entry in told)
      if (entry
          case Closing(:final item) || ExamAhead(exam: ExamDates(:final item)))
        item.id,
  };
  final pages = {
    for (final entry in told)
      if (entry is PriceChange) entry.page,
  };
  final weekly = <DateTime, List<FeedItem>>{};
  for (final item in items) {
    if (item.source == 'weekly' && isNew(item)) {
      weekly.putIfAbsent(weekOf(item), () => []).add(item);
    }
  }
  final fresh = <TodayEntry>[];
  final latest = <TodayEntry>[];
  for (final item in items) {
    if (item.source == 'weekly') {
      // Where the first of them would be.
      if (weekly[weekOf(item)] case final notices? when item == notices.first) {
        final jobs = notices.where((item) => item.topic == 'jobs').length;
        fresh.add(
          NewInGazette(weekOf(item), jobs: jobs, exams: notices.length - jobs),
        );
      }
    } else if (!isElectionNotice(item) &&
        !known.contains(item.id) &&
        !pages.contains(_priceNews(item))) {
      final entry = NoticeEntry(item, isNew: isNew(item));
      (entry.isNew ? fresh : latest).add(entry);
    }
  }
  return (fresh: fresh, latest: latest);
}

/// The page of Prices whose change [item] brings, if it brings one.
PricePage? _priceNews(FeedItem item) => switch (item.topic) {
  'rates' => PricePage.dollar,
  'prices' when isGasList(item) => PricePage.gas,
  'prices'
      when item.keyNumbers.any(
        (number) => fuelOrder.contains(shortLabel(number.label)),
      ) =>
    PricePage.fuel,
  _ => null,
};

DateTime _nextChange(PowerNow? power, DateTime clock, DateTime today) {
  final midnight = DateTime(today.year, today.month, today.day + 1);
  return [
        for (final cuts in power?.places ?? const <PlaceCuts>[]) ...[
          for (final cut in cuts.ahead) ...[cut.start, cut.end],
          for (final outage in cuts.outages) ?outage.end,
          ?cuts.checked?.add(PlaceCuts.current),
        ],
      ]
      .where((time) => time.isAfter(clock))
      .fold(midnight, (first, time) => time.isBefore(first) ? time : first);
}
