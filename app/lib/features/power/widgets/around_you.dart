import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/outages.dart';
import 'package:lanka_radar/features/power/cut_look.dart';

/// The cuts around a place: a row for each that is worth one, nearest first
/// (planned work, and breakdowns that cut off [_worth] homes or more), and a
/// line for all the rest, the small dots of the radar. Without any, [nothing]
/// says how far that is known.
class AroundYou extends StatelessWidget {
  const AroundYou({
    required this.cuts,
    required this.nothing,
    required this.now,
    this.note,
    super.key,
  });

  final List<NearbyCut> cuts;
  final String nothing;
  final DateTime now;

  /// "checked 10:14".
  final String? note;

  static const _worth = 10;
  static const _most = 5;

  static bool _small(NearbyCut near) =>
      near.cut.kind == OutageKind.breakdown && near.cut.customers < _worth;

  @override
  Widget build(BuildContext context) {
    final listed = cuts.where((near) => !_small(near)).take(_most).toSet();
    final rest = cuts.where((near) => !listed.contains(near)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading('Around you', note: note),
        for (final near in listed) _Row(near, now: now),
        if (cuts.isEmpty)
          _Line(nothing)
        else if (rest.isNotEmpty)
          _Line(_sum(rest)),
      ],
    );
  }

  static String _sum(List<NearbyCut> rest) {
    final off = homes(rest.fold(0, (sum, near) => sum + near.cut.customers));
    return switch ((rest.length, rest.every(_small))) {
      (1, true) => '1 small breakdown, $off',
      (1, false) => '1 more cut, $off',
      (final count, true) => '$count small breakdowns, $off in all',
      (final count, false) => '$count more cuts, $off in all',
    };
  }
}

class _Row extends StatelessWidget {
  const _Row(this.near, {required this.now});

  final NearbyCut near;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final NearbyCut(:cut) = near;
    final where = cutPlace(near);
    return EntryRow(
      icon: cutIcon(cut),
      iconColor: cut.kind == OutageKind.maintenance
          ? colors.tertiary
          : colors.onSurface,
      title: cutTitle(cut),
      detail: switch (cut) {
        Outage(:final end?) => '$where, until ${timeOn(end, now: now)}',
        Outage(:final start?) => '$where, reported ${timeOn(start, now: now)}',
        _ => where,
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: pageMargin, vertical: 6),
    child: Text(text, style: AppText.detail(context).copyWith(fontSize: 14.3)),
  );
}
