import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/dates.dart';

/// A cut at a place, as the phone saw it come and go.
final class SeenCut extends Equatable {
  const SeenCut({
    required this.key,
    required this.from,
    required this.seen,
    this.exact = true,
    this.until,
    this.to,
  });

  static SeenCut? fromJson(Object? json) => switch (json) {
    {
      'key': final String key,
      'from': final String from,
      'seen': final String seen,
    } =>
      SeenCut(
        key: key,
        from: DateTime.parse(from),
        seen: DateTime.parse(seen),
        exact: json['exact'] != false,
        until: _time(json['until']),
        to: _time(json['to']),
      ),
    _ => null,
  };

  /// How long a cut without an end is taken to have lasted after it was last
  /// seen: the phone looks about once an hour, so a longer silence says that
  /// the phone was off, not that the cut went on.
  static const unseen = Duration(hours: 1);

  /// Tells it from the place's other cuts.
  final String key;

  /// A breakdown's report time or a load shedding slot's start. Planned work is
  /// listed without one: then it is when the phone first saw it.
  final DateTime from;

  /// See [OffSince].
  final bool exact;

  /// When EDLCare last listed it.
  final DateTime seen;

  /// When it should end, if EDLCare says.
  final DateTime? until;

  /// When it ended; null while it is still listed as far as the phone knows.
  final DateTime? to;

  /// When it ended or, while nobody has seen that, until when it counts:
  /// [now], or the end it should have if that came first. Without one it
  /// counts for [unseen] after it was last listed.
  DateTime endBy(DateTime now) {
    final until = this.until;
    final end =
        to ?? (until != null && until.isAfter(seen) ? until : seen.add(unseen));
    return end.isBefore(now) ? end : now;
  }

  SeenCut _again(DateTime now, DateTime? until) =>
      SeenCut(key: key, from: from, exact: exact, seen: now, until: until);

  SeenCut _over(DateTime now) => SeenCut(
    key: key,
    from: from,
    exact: exact,
    seen: seen,
    until: until,
    to: endBy(now),
  );

  Map<String, Object?> toJson() => {
    'key': key,
    'from': from.toIso8601String(),
    if (!exact) 'exact': false,
    'seen': seen.toIso8601String(),
    'until': ?until?.toIso8601String(),
    'to': ?to?.toIso8601String(),
  };

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.parse(value) : null;

  @override
  List<Object?> get props => [key, from, exact, seen, until, to];
}

/// A stretch without power, however many cuts it was.
typedef OffSpell = ({DateTime from, DateTime to, bool exact});

/// A day and how long the power was off, as far as the phone saw; null for a
/// day it never looked.
typedef DayOff = ({DateTime day, Duration? off});

/// The cuts a place has had, kept on the phone: EDLCare lists only what is on
/// now, so each look at it adds what it finds.
final class PowerLog extends Equatable {
  const PowerLog({
    required this.spot,
    required this.since,
    required this.looked,
    required this.days,
    this.cuts = const [],
  });

  static PowerLog? fromJson(Object? json) => switch (json) {
    {
      'spot': final String spot,
      'since': final String since,
      'looked': final String looked,
      'days': final List<Object?> days,
      'cuts': final List<Object?> cuts,
    } =>
      PowerLog(
        spot: spot,
        since: DateTime.parse(since),
        looked: DateTime.parse(looked),
        days: {
          for (final day in days)
            if (day is String) DateTime.parse(day),
        },
        cuts: [for (final cut in cuts) ?SeenCut.fromJson(cut)],
      ),
    _ => null,
  };

  /// How long a cut is kept, and that the phone looked on a day.
  static const kept = Duration(days: 60);

  /// Planned work first seen this soon after a look without it began in
  /// between: near enough to say since when.
  static const _betweenLooks = Duration(minutes: 90);

  /// The area and point it is about ([spotOf]): a place that moves starts a new
  /// log.
  final String spot;

  /// The first look, and the last.
  final DateTime since;
  final DateTime looked;

  /// The days with a look. On the others nobody knows whether there were cuts:
  /// the phone was off, or EDLCare didn't answer.
  final Set<DateTime> days;

  /// In the order they were first seen.
  final List<SeenCut> cuts;

  static String spotOf(Place place) =>
      '${place.area?.id}:${place.point?.lat},${place.point?.lon}';

  /// The log of [place] with what a look at [now] found: the [outages] listed
  /// there, and the load shedding [slots] of its group, of which those that
  /// have started count. One logged that starts at or after [slotsFrom] and is
  /// no longer among them was called off.
  static PowerLog after(
    PowerLog? held,
    Place place, {
    required DateTime now,
    required List<Outage> outages,
    List<PlannedCut> slots = const [],
    DateTime? slotsFrom,
  }) {
    final spot = spotOf(place);
    final last = held != null && held.spot == spot ? held : null;
    final watched =
        last != null && now.difference(last.looked) <= _betweenLooks;
    final listed = {for (final outage in outages) _keyOf(outage): outage};
    final scheduled = {for (final slot in slots) _keyOfSlot(slot)};
    bool calledOff(SeenCut cut) =>
        cut.key.startsWith(_slot) &&
        slotsFrom != null &&
        !cut.from.isBefore(slotsFrom) &&
        !scheduled.contains(cut.key);
    final before = [
      for (final cut in last?.cuts ?? const <SeenCut>[])
        if (!calledOff(cut)) cut,
    ];
    final logged = {for (final cut in before) cut.key};
    final cuts = [
      for (final cut in before)
        if (cut.to != null)
          cut
        else if (listed.remove(cut.key) case final outage?)
          cut._again(now, outage.end)
        else
          cut._over(now),
      for (final MapEntry(:key, value: Outage(:start, :end)) in listed.entries)
        SeenCut(
          key: key,
          from: start ?? now,
          exact: start != null || watched,
          seen: now,
          until: end,
        ),
      // A slot has its times from the schedule: seen once, it is all there.
      for (final slot in slots)
        if (!slot.start.isAfter(now) && !logged.contains(_keyOfSlot(slot)))
          SeenCut(
            key: _keyOfSlot(slot),
            from: slot.start,
            seen: slot.start,
            until: slot.end,
            to: slot.end,
          ),
    ];
    final oldest = now.subtract(kept);
    return PowerLog(
      spot: spot,
      since: last?.since ?? now,
      looked: now,
      days: {
        for (final day in {...?last?.days, dayOf(now)})
          if (day.isAfter(oldest)) day,
      },
      cuts: [
        for (final cut in cuts)
          if (cut.endBy(now).isAfter(oldest)) cut,
      ],
    );
  }

  static String _keyOf(Outage outage) =>
      outage.id ?? '${outage.kind.name} ${outage.time?.toIso8601String()}';

  static const _slot = 'slot ';

  static String _keyOfSlot(PlannedCut slot) => '$_slot${slot.id}';

  /// The stretches without power up to [now], oldest first: cuts that overlap
  /// or follow at once are one.
  List<OffSpell> spells(DateTime now) {
    final spells = <OffSpell>[];
    for (final cut in [...cuts]..sort((a, b) => a.from.compareTo(b.from))) {
      // Over before it began: the phone's clock and EDLCare's differ.
      if (cut.to case final end? when !cut.from.isBefore(end)) {
        continue;
      }
      final to = cut.endBy(now);
      if (spells.lastOrNull case final before?
          when !cut.from.isAfter(before.to)) {
        spells.last = (
          from: before.from,
          to: to.isAfter(before.to) ? to : before.to,
          exact: before.exact,
        );
      } else {
        spells.add((from: cut.from, to: to, exact: cut.exact));
      }
    }
    return spells;
  }

  /// Since when the power was off at the last look, if it was.
  OffSince? get off {
    if (cuts.every((cut) => !(cut.to?.isAfter(looked) ?? true))) {
      return null;
    }
    final OffSpell(:from, :exact) = spells(looked).last;
    return (at: from, exact: exact);
  }

  /// Since when the power was off at [time]; null if it wasn't.
  OffSince? offAt(DateTime time) {
    for (final OffSpell(:from, :to, :exact) in spells(time)) {
      if (!from.isAfter(time) && !to.isBefore(time)) {
        return (at: from, exact: exact);
      }
    }
    return null;
  }

  /// The last [count] days, today last, with how long the power was off.
  List<DayOff> lastDays(DateTime now, {int count = 30}) {
    final spells = this.spells(now);
    DayOff on(DateTime day) {
      final next = DateTime(day.year, day.month, day.day + 1);
      final off = _offBetween(spells, day, next);
      // A breakdown first seen today can have begun on a day without a look.
      final known = off > Duration.zero || days.contains(day);
      return (day: day, off: known ? off : null);
    }

    return [
      for (var back = count - 1; back >= 0; back--)
        on(DateTime(now.year, now.month, now.day - back)),
    ];
  }

  static Duration _offBetween(
    List<OffSpell> spells,
    DateTime start,
    DateTime end,
  ) {
    var off = Duration.zero;
    for (final spell in spells) {
      final from = spell.from.isAfter(start) ? spell.from : start;
      final to = spell.to.isBefore(end) ? spell.to : end;
      if (from.isBefore(to)) {
        off += to.difference(from);
      }
    }
    return off;
  }

  Map<String, Object?> toJson() => {
    'spot': spot,
    'since': since.toIso8601String(),
    'looked': looked.toIso8601String(),
    'days': [for (final day in days) isoDay(day)],
    'cuts': [for (final cut in cuts) cut.toJson()],
  };

  @override
  List<Object?> get props => [spot, since, looked, days, cuts];
}
