import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/outages.dart';

/// A day's load shedding at a place.
typedef SheddingDay = ({DateTime day, List<PlannedCut> slots});

/// The load shedding a place has today and tomorrow: its hours in words, and on
/// the day's 24 hours.
class LoadShedding extends StatelessWidget {
  const LoadShedding({
    required this.days,
    required this.now,
    this.group,
    super.key,
  });

  final List<SheddingDay> days;
  final DateTime now;
  final String? group;

  /// The days from [now] on with slots at a place, one on now with them.
  static List<SheddingDay> daysOf(PlaceCuts cuts, DateTime now) {
    final slots = [
      for (final Outage(:id, :from, :time) in cuts.outages)
        if ((id, from, time) case (final id?, final from?, final end?))
          PlannedCut(id: id, start: from, end: end),
      ...cuts.ahead,
    ];
    return [
      for (var ahead = 0; ahead < 2; ahead++)
        if (DateTime(now.year, now.month, now.day + ahead) case final day)
          if ([
                for (final slot in slots)
                  if (daysBetween(day, slot.start) == 0) slot,
              ]
              case final slots when slots.isNotEmpty)
            (day: day, slots: slots),
    ];
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Heading(
        'Load shedding',
        note: switch (group) {
          final group? => 'group $group',
          _ => null,
        },
      ),
      for (final (index, day) in days.indexed)
        _Day(day: day, now: now, hours: index == days.length - 1),
    ],
  );
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.now, required this.hours});

  final SheddingDay day;
  final DateTime now;

  /// With the hours named under it, as the last one has.
  final bool hours;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(pageMargin, 8, pageMargin, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(
                  cutDay(day.slots.first, now: now),
                  style: AppText.row(context),
                ),
                Text(
                  [for (final slot in day.slots) cutHours(slot)].join(', '),
                  style: AppText.value(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ExcludeSemantics(
              child: DrawIn(
                builder: (context, drawn) => CustomPaint(
                  painter: _LanePainter(
                    slots: day.slots,
                    day: day.day,
                    now: daysBetween(day.day, now) == 0 ? now : null,
                    drawn: drawn,
                    color: colors.tertiary,
                    track: colors.surfaceContainerHigh,
                    mark: colors.onSurface,
                    page: colors.surface,
                  ),
                  child: const SizedBox(height: 20, width: double.infinity),
                ),
              ),
            ),
            if (hours)
              ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final hour in const [0, 6, 12, 18, 24])
                      Text(
                        clock(hour * 60),
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.4),
                        style: AppText.detail(
                          context,
                        ).copyWith(fontSize: 11.5, fontFeatures: tabular),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A day from midnight to midnight, its slots filled in and now marked.
class _LanePainter extends CustomPainter {
  const _LanePainter({
    required this.slots,
    required this.day,
    required this.now,
    required this.drawn,
    required this.color,
    required this.track,
    required this.mark,
    required this.page,
  });

  final List<PlannedCut> slots;
  final DateTime day;
  final DateTime? now;
  final double drawn;
  final Color color;
  final Color track;
  final Color mark;
  final Color page;

  static const _thick = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    double x(DateTime time) =>
        (time.difference(day).inMinutes / (24 * 60)).clamp(0.0, 1.0) *
        size.width;
    void bar(double from, double to, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(
        from,
        middle - _thick / 2,
        to,
        middle + _thick / 2,
        const Radius.circular(_thick / 2),
      ),
      Paint()..color = color,
    );
    bar(0, size.width, track);
    for (final slot in slots) {
      final from = x(slot.start);
      bar(from, from + (x(slot.end) - from) * drawn, color);
    }
    if (now case final now?) {
      final at = Rect.fromCenter(
        center: Offset(x(now).clamp(1.5, size.width - 1.5), middle),
        width: 3,
        height: 18,
      );
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(at.inflate(2), const Radius.circular(4)),
          Paint()..color = page,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(at, const Radius.circular(2)),
          Paint()..color = mark,
        );
    }
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      old.drawn != drawn ||
      old.now != now ||
      old.day != day ||
      old.slots != slots ||
      old.color != color;
}
