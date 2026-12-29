import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/radar.dart';
import 'package:lanka_radar/core/data/health.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/sources/cubit/sources_cubit.dart';

/// Every source on the radar, nearer the centre the fresher (GitHub's on the
/// right, the phone's on the left), then listed by who reads it with when it
/// last answered, any trouble first. A tap on a row rings its blip.
class SourcesPage extends StatefulWidget {
  const SourcesPage({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (context) => const SourcesPage());

  @override
  State<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends State<SourcesPage> {
  String? _picked;

  void _pick(String name) =>
      setState(() => _picked = _picked == name ? null : name);

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => SourcesCubit(context.read())..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Sources')),
      body: BlocBuilder<SourcesCubit, Health?>(
        builder: (context, health) {
          if (health == null) {
            return const SizedBox.shrink();
          }
          final now = DateTime.now();
          final ran = health.workflowRan;
          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              _Scope(health: health, now: now, picked: _picked),
              Heading(
                'Read by GitHub',
                note: switch (ran) {
                  null => 'Not run yet',
                  final ran when health.workflowStale(now) =>
                    'Not run since ${longDate(ran, today: now)}',
                  final ran => 'Last run ${_when(ran, now)}',
                },
              ),
              ..._rows(health.github, now),
              const SizedBox(height: 12),
              const Heading(
                'Read by this phone',
                note: 'Only answer inside Sri Lanka',
              ),
              ..._rows(health.phone, now),
            ],
          );
        },
      ),
    ),
  );

  List<Widget> _rows(List<SourceHealth> sources, DateTime now) => [
    if (sources.isEmpty) const Note('Nothing checked yet.'),
    for (final state in _State.values)
      for (final source in sources)
        if (_State.of(source, now) == state)
          _SourceRow(
            source: source,
            state: state,
            now: now,
            picked: source.name == _picked,
            onTap: () => _pick(source.name),
          ),
  ];
}

/// How a source is doing, the worst first.
enum _State {
  /// It used to answer, or should have, and hasn't for a day.
  quiet,

  /// It answered within the day, but not the last time.
  failed,

  /// Never answered here, as on a phone abroad.
  unreached,

  /// Left alone on purpose.
  paused,
  fine;

  static _State of(SourceHealth source, DateTime now) => source.paused
      ? paused
      : source.isStale(now)
      ? quiet
      : source.notReached
      ? unreached
      : source.lastError != null
      ? failed
      : fine;
}

/// "13:27", or with its day when that isn't today.
String _when(DateTime time, DateTime now) => daysBetween(time, now) == 0
    ? clock(time.hour * 60 + time.minute)
    : dayTime(time, today: now);

/// The sources on the radar.
class _Scope extends StatelessWidget {
  const _Scope({required this.health, required this.now, required this.picked});

  final Health health;
  final DateTime now;
  final String? picked;

  /// Each side's sources spread over this much of a turn, clear of the rings'
  /// labels below the centre.
  static const _side = 0.4;
  static const _right = 0.04;
  static const _left = 0.56;

  /// How far out something this many hours old sits: the last hours get the
  /// most room, a day old is the edge, and nothing sits so near the centre that
  /// the blips would cover each other. A phone's clock that runs behind makes
  /// the hours negative.
  static double _distance(double hours) =>
      math.pow(math.max(hours, 0) / 24, 0.3).clamp(0.2, 1).toDouble();

  static final _rings = [
    (_distance(1), '1 h'),
    (_distance(6), '6 h'),
    (_distance(24), '1 day'),
  ];

  List<Blip> _blips(
    ColorScheme colors,
    List<SourceHealth> sources,
    double from,
  ) => [
    for (final (index, source) in sources.indexed)
      Blip(
        turn: from + (index + 0.5) / sources.length * _side,
        distance: switch (source.lastSuccess) {
          final success? when !source.isStale(now) => _distance(
            now.difference(success).inMinutes / 60,
          ),
          _ => 1,
        },
        color: switch (_State.of(source, now)) {
          _State.quiet => colors.tertiary,
          _State.paused => colors.outline,
          _ => source.lastSuccess == null ? colors.outline : colors.primary,
        },
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final all = [...health.github, ...health.phone];
    final picked = all.indexWhere((source) => source.name == this.picked);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 26),
      child: Center(
        child: Semantics(
          label: 'A radar of the sources, the last read nearest the middle',
          image: true,
          excludeSemantics: true,
          child: RadarScope(
            size: 264,
            blips: [
              ..._blips(colors, health.github, _right),
              ..._blips(colors, health.phone, _left),
            ],
            rings: _rings,
            picked: picked < 0 ? null : picked,
          ),
        ),
      ),
    );
  }
}

/// A source and when it last answered, in one quiet line; or what is wrong
/// with it, marked by an icon. Picked, it also says why the last try failed.
class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.source,
    required this.state,
    required this.now,
    required this.picked,
    required this.onTap,
  });

  final SourceHealth source;
  final _State state;
  final DateTime now;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: Motion.of(context, Motion.short),
      color: picked
          ? colors.surfaceContainerLowest
          : colors.surfaceContainerLowest.withValues(alpha: 0),
      child: Material(
        type: MaterialType.transparency,
        child: state == _State.fine ? _fine(context) : _trouble(context),
      ),
    );
  }

  Widget _fine(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(
          horizontal: pageMargin,
          vertical: 6,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                source.name,
                style: AppText.row(
                  context,
                ).copyWith(fontWeight: FontWeight.w400),
              ),
            ),
            const SizedBox(width: 12),
            EndText(switch (source.lastSuccess) {
              null => 'Not checked yet',
              final success => _when(success, now),
            }),
          ],
        ),
      ),
    ),
  );

  Widget _trouble(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final success = source.lastSuccess;
    final error = source.paused ? null : source.lastError;
    return EntryRow(
      icon: switch (state) {
        _State.paused => AppIcons.paused,
        _State.unreached => AppIcons.site,
        _ => AppIcons.warning,
      },
      iconColor: state == _State.quiet
          ? colors.onSurface
          : colors.onSurfaceVariant,
      title: source.name,
      detail: switch ((state, success)) {
        (_State.paused, _) => 'Paused for now',
        (_State.unreached, _) => 'Not reached yet',
        (_State.quiet, null) => 'Never answered',
        (_State.quiet, final success?) =>
          'No answer since ${longDate(success, today: now)}',
        _ => 'The last try failed',
      },
      below: picked && error != null
          ? Text(error, style: AppText.detail(context))
          : null,
      end: success == null || state != _State.failed
          ? null
          : EndText(_when(success, now)),
      onTap: onTap,
    );
  }
}
