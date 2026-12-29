import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/shown.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/choice_pills.dart';
import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/outages.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/core/links.dart';
import 'package:lanka_radar/core/location.dart';
import 'package:lanka_radar/core/system_settings.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';
import 'package:lanka_radar/features/power/place_look.dart';
import 'package:lanka_radar/features/power/place_status.dart';
import 'package:lanka_radar/features/power/view/place_page.dart';
import 'package:lanka_radar/features/power/widgets/around_you.dart';
import 'package:lanka_radar/features/power/widgets/hours_chart.dart';
import 'package:lanka_radar/features/power/widgets/load_shedding.dart';
import 'package:lanka_radar/features/power/widgets/places_list.dart';
import 'package:lanka_radar/features/power/widgets/power_answer.dart';
import 'package:lanka_radar/features/power/widgets/power_radar.dart';

/// Power: a place in the middle of the cuts around it, whether its power is on
/// and why not, and its hours without power, from EDLCare's outage map.
class PowerTab extends StatefulWidget {
  const PowerTab({
    this.open = openExternally,
    this.locate = locatePhone,
    this.settings = const SystemSettings(),
    super.key,
  });

  final OpenLink open;
  final Locate locate;
  final SystemSettings settings;

  @override
  State<PowerTab> createState() => _PowerTabState();
}

class _PowerTabState extends State<PowerTab> {
  late final _cubit = context.read<PowerCubit>();
  late final AppLifecycleListener _app;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _app = AppLifecycleListener(
      onHide: () => _cubit.watch(onScreen: false),
      onShow: () {
        if (_shown) {
          _cubit.watch(onScreen: true);
          unawaited(_cubit.show());
        }
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shown = TickerMode.valuesOf(context).enabled;
    _cubit.watch(onScreen: _shown);
  }

  @override
  void dispose() {
    _cubit.watch(onScreen: false);
    _app.dispose();
    super.dispose();
  }

  /// Between one group and the next.
  static const _gap = SizedBox(height: 12);

  void _add() => unawaited(
    _edit(Place(id: _cubit.newId(), name: _cubit.newName()), isNew: true),
  );

  Future<void> _edit(Place place, {bool isNew = false}) async {
    final outcome = await Navigator.of(context).push(
      MaterialPageRoute<PlaceOutcome>(
        builder: (context) => PlacePage.editor(
          _cubit,
          place,
          isNew: isNew,
          locate: widget.locate,
        ),
      ),
    );
    if (outcome == null || !mounted) {
      return;
    }
    _tell(outcome);
    if (outcome case PlaceSaved(isNew: true)) {
      await _offerAlarms();
    }
  }

  /// A word on what just happened to a place, with Undo for a removal.
  void _tell(PlaceOutcome outcome) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(switch (outcome) {
        PlaceSaved(:final place, isNew: true) => SnackBar(
          content: Text('${place.name} added. Checking for cuts there.'),
        ),
        PlaceSaved(:final place) => SnackBar(
          content: Text('Changes to ${place.name} saved'),
        ),
        PlaceRemoved(:final place, :final index) => SnackBar(
          content: Text('${place.name} removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => unawaited(_cubit.restore(place, index)),
          ),
        ),
      });
  }

  /// Once, after a place is added: without Alarms & reminders (off on new
  /// installs from Android 14), Android may send a reminder up to an hour late.
  Future<void> _offerAlarms() async {
    if (!await context.read<AlertsRepository>().offerAlarmsOnce() || !mounted) {
      return;
    }
    final allow = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const TwoToneIcon(AppIcons.hours, size: 28),
        title: const Text('On-time reminders'),
        content: const Text(
          'Allow alarms so load shedding reminders come 30 min before.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    if (allow ?? false) {
      await widget.settings.openAlarms();
    }
  }

  void _share(PlaceCuts cuts) =>
      shareText(context, cutShare(cuts, checked: cuts.checked));

  @override
  Widget build(BuildContext context) => WhileShown<PowerCubit, PowerState>(
    builder: (context, state) {
      final places = state.setup?.places;
      if (places == null) {
        // Read from the phone in a moment; a spinner here would only flash.
        return const SizedBox.shrink();
      }
      final place = state.shown;
      return place == null
          ? _Invite(onAdd: _add)
          : RefreshIndicator(
              onRefresh: _cubit.check,
              child: CustomScrollView(
                primary: true,
                slivers: [
                  SliverList.list(children: _parts(state, places, place)),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            );
    },
  );

  List<Widget> _parts(PowerState state, List<Place> places, Place place) {
    final now = state.now;
    final status = placeStatus(state, place);
    final cuts = state.cutsAt(place);
    final known = status.power != PlacePower.unknown;
    final around = state.around[place.id] ?? const PowerAround();
    final nothing = _nothingAround(state, place, around);
    final shedding = known
        ? LoadShedding.daysOf(cuts!, now)
        : const <SheddingDay>[];
    final log = state.logs[place.id];
    return [
      if (places.length > 1)
        ChoicePills(
          labels: [for (final place in places) place.name],
          selected: places.indexOf(place),
          dots: {
            for (final (index, place) in places.indexed)
              if (state.isOff(place)) index: 'No power',
          },
          onSelected: (index) => _cubit.pick(places[index]),
        ),
      PowerRadar(
        icon: placeLook(place.name).filled,
        power: status.power,
        cuts: known ? around.cuts : const [],
        sweep: status.live ? RadarSweep.turning : RadarSweep.gone,
        label: around.cuts.isEmpty
            ? nothing ?? 'Not checked yet'
            : 'Cuts within 10 km: ${around.cuts.length}. '
                  'The nearest is ${cutPlace(around.cuts.first)}',
      ),
      PowerAnswer(
        status: status,
        cuts: cuts,
        now: now,
        onAction: () => unawaited(switch (status.action) {
          StatusAction.finish => _edit(place),
          _ => _cubit.check(),
        }),
        onLongPress: state.isOff(place) ? () => _share(cuts!) : null,
      ),
      if (shedding.isNotEmpty) ...[
        _gap,
        LoadShedding(days: shedding, now: now, group: cuts!.group),
      ] else if (known && state.finding && cuts!.group == null) ...[
        _gap,
        const Heading('Load shedding', note: 'looking up its group'),
      ],
      if (known && nothing != null) ...[
        _gap,
        AroundYou(
          cuts: around.cuts,
          nothing: nothing,
          now: now,
          note: 'checked ${timeOn(cuts!.checked!, now: now)}',
        ),
      ],
      if (log != null) ...[
        _gap,
        HoursWithoutPower(key: ValueKey(place.id), log: log, now: now),
      ],
      _gap,
      PlacesList(
        state: state,
        onOpen: _edit,
        onAdd: places.length < PowerSetup.most ? _add : null,
        onShare: _share,
      ),
      SourceLink(
        "EDLCare's outage map",
        onTap: () => unawaited(widget.open(EdlCare.outageMap)),
      ),
    ];
  }

  /// What can be said when no cut is listed around [place]; null when it was
  /// last looked at too long ago to say anything.
  static String? _nothingAround(
    PowerState state,
    Place place,
    PowerAround around,
  ) {
    final checked = state.cutsAt(place)?.checked;
    if (checked == null ||
        state.now.difference(checked) >= NowRepository.aroundFresh) {
      return null;
    }
    return around.whole
        ? 'No cuts within 10 km'
        : state.readingAround
        ? 'Looking at the areas nearby'
        : 'No cuts within 10 km in the ${place.area!.name} area';
  }
}

/// With no place yet: what Power does, and the way to start.
class _Invite extends StatelessWidget {
  const _Invite({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    primary: true,
    slivers: [
      const SliverToBoxAdapter(
        child: PowerRadar(
          icon: AppIcons.homePlace,
          power: PlacePower.on,
          sweep: RadarSweep.resting,
          label: 'A radar with your home in the middle',
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(pageMargin, 10, pageMargin, 22),
        sliver: SliverList.list(
          children: [
            Text('Watch for power cuts', style: PowerAnswer.large(context)),
            const SizedBox(height: 3),
            Text(
              'Why the power is off at home, and when it should be back.',
              style: AppText.detail(context).copyWith(fontSize: 15.5),
            ),
          ],
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        sliver: SliverToBoxAdapter(
          child: FilledButton(
            onPressed: onAdd,
            child: const Text('Add your home'),
          ),
        ),
      ),
    ],
  );
}
