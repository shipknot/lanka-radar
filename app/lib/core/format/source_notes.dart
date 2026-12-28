import 'package:lanka_radar/core/data/health.dart';
import 'package:lanka_radar/core/format/dates.dart';

/// How long a source may miss before its prices say so: they come once a day
/// at most, and some not on weekends.
const _missed = Duration(days: 2);

/// Why the prices [who] ("HARTI") gives may be old: its [source] is paused, or
/// its website stopped answering. Null while it answers, and when the phone
/// itself was offline, which none of the other sources got through either.
String? sourceNote(
  Health? health,
  String source, {
  required String who,
  required DateTime now,
}) {
  final phone = health?.phone ?? const <SourceHealth>[];
  final asked = phone.where((each) => each.source == source).firstOrNull;
  if (asked == null) {
    return null;
  }
  if (asked.paused) {
    return '$who is paused for now. These are its last prices.';
  }
  final last = asked.lastSuccess;
  if (last == null ||
      asked.lastError == null ||
      now.difference(last) < _missed) {
    return null;
  }
  final othersAnswer = phone.any(
    (other) =>
        other.lastSuccess != null &&
        other.lastSuccess!.difference(last) >= const Duration(days: 1),
  );
  return othersAnswer
      ? "$who's website hasn't answered since "
            '${longDate(last, today: now)}. These are its last prices.'
      : null;
}
