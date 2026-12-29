import 'dart:math' as math;

import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/numbers.dart';

/// "Power cut at Home" or "2 power cuts at Work".
String powerCutsTitle(int count, String place) => switch (count) {
  0 => 'No power cuts at $place',
  1 => 'Power cut at $place',
  _ => '$count power cuts at $place',
};

/// The places with a cut, in one line: "Power cut at Home", "2 power cuts at
/// Home" or "Power cuts at Home and Work".
String cutPlacesTitle(List<PlaceCuts> cut) => cut.length == 1
    ? powerCutsTitle(cut.single.outages.length, cut.single.place.name)
    : 'Power cuts at ${listAnd([for (final cuts in cut) cuts.place.name])}';

/// "A breakdown since 09:24", "Work on the lines until 17:00" or "Load shedding
/// until 20:30".
String outageSentence(Outage outage) =>
    [_capital(cutReason(outage)), ?outageWhen(outage)].join(' ');

/// Why the power is off, in plain words for a sentence: "a breakdown", "trees
/// being cut near the lines".
String cutReason(Outage outage) => switch (outage.kind) {
  OutageKind.breakdown => 'a breakdown',
  OutageKind.maintenance => listAnd([
    for (final reason in _reasons(outage)) reason.whole,
  ]),
};

/// Under "No power at Home": "Planned: trees being cut near the lines", "A
/// breakdown".
String cutWhy(Outage outage) =>
    outage.kind == OutageKind.breakdown ||
        outage.from != null ||
        _reasons(outage).every({_repair, _unnamed}.contains)
    ? _capital(cutReason(outage))
    : 'Planned: ${cutReason(outage)}';

/// Why a place has no power: [cutWhy] of the first cut there, and how many
/// more there are.
String cutsWhy(List<Outage> outages) => outages.length == 1
    ? cutWhy(outages.single)
    : '${cutWhy(outages.first)}, and ${outages.length - 1} more';

/// Since when a place has no power, as far as EDLCare or the phone knows: "Off
/// since 09:05", "Reported 07:06" or, for work that was already on when the
/// phone first looked, "First seen 10:14".
String? offSince(PlaceCuts cuts, {required DateTime now}) {
  final off = cuts.off;
  if (off == null) {
    return null;
  }
  final time = timeOn(off.at, now: now);
  final reported = cuts.outages.any(
    (outage) => outage.kind == OutageKind.breakdown && outage.time == off.at,
  );
  return reported
      ? 'Reported $time'
      : off.exact
      ? 'Off since $time'
      : 'First seen $time';
}

/// "Back by 17:00"; null while nobody says.
String? backBy(PlaceCuts cuts, {required DateTime now}) => switch (cuts.until) {
  null => null,
  final until when until.isBefore(now) =>
    'Was due by ${timeOn(until, now: now)}',
  final until => 'Back by ${timeOn(until, now: now)}',
};

/// A cut in a list: "Trees being cut, 211 homes".
String cutTitle(Outage outage) {
  final what = switch (outage.kind) {
    OutageKind.breakdown => 'Breakdown',
    OutageKind.maintenance => _capital(
      listAnd([for (final reason in _reasons(outage)) reason.short]),
    ),
  };
  return outage.customers == 0 ? what : '$what, ${homes(outage.customers)}';
}

/// "1 home", "5,513 homes".
String homes(int count) =>
    count == 1 ? '1 home' : '${amount(count.toDouble())} homes';

typedef _Reason = ({String short, String whole});

const _Reason _repair = (
  short: 'breakdown being repaired',
  whole: 'a breakdown being repaired',
);

const _Reason _unnamed = (short: 'planned work', whole: 'planned work');

/// EDLCare's reasons for planned work, in words people use: whole, and short for
/// a list. One it hasn't given before keeps its own words.
List<_Reason> _reasons(Outage outage) => {
  for (final reason in (outage.reason ?? '').split(','))
    switch (reason.trim().toLowerCase()) {
      '' => _unnamed,
      'way leaves' => (
        short: 'trees being cut',
        whole: 'trees being cut near the lines',
      ),
      'maintenance' => (short: 'work on the lines', whole: 'work on the lines'),
      'augmentation' => (
        short: 'lines being upgraded',
        whole: 'lines being upgraded',
      ),
      final other when other.startsWith('breakdown') => _repair,
      final other => (short: other, whole: other),
    },
}.toList();

String _capital(String text) =>
    '${text.substring(0, 1).toUpperCase()}${text.substring(1)}';

const _ways = [
  'north',
  'north-east',
  'east',
  'south-east',
  'south',
  'south-west',
  'west',
  'north-west',
];

/// How far a cut is and which way: "4 km north-west", "400 m east".
String cutPlace(NearbyCut near) {
  final way = _ways[(near.turn * _ways.length).round() % _ways.length];
  final hundreds = math.max(1, (near.km * 10).round());
  return hundreds < 10
      ? '${hundreds * 100} m $way'
      : '${near.km.round()} km $way';
}

/// A time today as "17:00", and on another day "17:00 tomorrow", "17:00
/// yesterday" or "17:00 on 30 Dec".
String timeOn(DateTime time, {required DateTime now}) {
  final at = clock(time.hour * 60 + time.minute);
  return switch (daysBetween(now, time)) {
    0 => at,
    1 => '$at tomorrow',
    -1 => '$at yesterday',
    _ => '$at on ${cardDate(time, today: now)}',
  };
}

/// "45 minutes", "1 hour" or, to the nearest half, "6.5 hours". One that has
/// just begun has been a minute.
String hoursOff(Duration off) {
  final minutes = math.max(1, off.inMinutes);
  if (minutes < 60) {
    return minutes == 1 ? '1 minute' : '$minutes minutes';
  }
  final halves = (minutes / 30).round();
  final hours = halves ~/ 2;
  return halves == 2
      ? '1 hour'
      : halves.isEven
      ? '$hours hours'
      : '$hours.5 hours';
}

/// When a cut began or should end: "since 09:24" or "until 17:00"; null
/// without a time.
String? outageWhen(Outage outage) {
  final time = outage.time;
  if (time == null) {
    return null;
  }
  final at = clock(time.hour * 60 + time.minute);
  return switch (outage.kind) {
    OutageKind.breakdown => 'since $at',
    OutageKind.maintenance => 'until $at',
  };
}

/// The day a cut to come starts, from [now]: "Today", "Tomorrow" or "Sun 25
/// Oct".
String cutDay(PlannedCut cut, {required DateTime now}) {
  final start = cut.start;
  return switch (DateTime.utc(
    start.year,
    start.month,
    start.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => weekdayDate(start),
  };
}

/// Its hours: "19:30 to 20:30", and "22:00 to 02:00" across midnight.
String cutHours(PlannedCut cut) {
  String at(DateTime time) => clock(time.hour * 60 + time.minute);
  return '${at(cut.start)} to ${at(cut.end)}';
}

/// When a cut to come is: "Today 19:30 to 20:30", "Sun 25 Oct 09:00 to
/// 17:00".
String cutTimes(PlannedCut cut, {required DateTime now}) =>
    '${cutDay(cut, now: now)} ${cutHours(cut)}';

/// "Home and Work", "Home, Work and School".
String listAnd(List<String> names) => names.length < 2
    ? names.join()
    : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
