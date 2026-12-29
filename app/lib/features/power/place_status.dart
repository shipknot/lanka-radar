import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/outages.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';

/// Whether a place has power, as far as EDLCare says.
enum PlacePower { on, off, unknown }

/// What can be done about how a place stands.
enum StatusAction {
  finish('Finish'),
  retry('Try again');

  const StatusAction(this.label);

  final String label;
}

/// What Power says of the place shown: the answer in large words, why, a line
/// more when what shows isn't from now, and at most one thing to do.
final class PlaceStatus extends Equatable {
  const PlaceStatus({
    required this.power,
    required this.title,
    this.why,
    this.note,
    this.action,
    this.live = false,
  });

  final PlacePower power;

  /// "No power at Home".
  final String title;

  /// "Planned: trees being cut near the lines".
  final String? why;

  /// "Couldn't check, last seen 10:14".
  final String? note;
  final StatusAction? action;

  /// EDLCare is answering or being asked: the radar turns.
  final bool live;

  @override
  List<Object?> get props => [power, title, why, note, action, live];
}

PlaceStatus placeStatus(PowerState state, Place place) {
  final name = place.name;
  if (!place.ready) {
    return PlaceStatus(
      power: PlacePower.unknown,
      title: 'Finish setting up $name',
      why: place.area == null
          ? 'Pick its CEB area and where it is.'
          : 'Set where it is.',
      action: StatusAction.finish,
    );
  }
  final cuts = state.cutsAt(place);
  final checked = cuts?.checked;
  final paused = state.power?.paused ?? false;
  final failed = state.failedFor(cuts);

  if (cuts == null || checked == null) {
    if (paused) {
      return PlaceStatus(
        power: PlacePower.unknown,
        title: "Can't check $name yet",
        why: 'EDLCare is paused for now.',
      );
    }
    return failed
        ? PlaceStatus(
            power: PlacePower.unknown,
            title: "Couldn't check $name",
            why: 'Check the connection and try again.',
            action: StatusAction.retry,
          )
        : PlaceStatus(
            power: PlacePower.unknown,
            title: 'Checking $name',
            live: true,
          );
  }

  final off = cuts.outages.isNotEmpty;
  final old = !cuts.isCurrentAt(state.now);
  final past = !state.isCurrent(cuts);
  final gap = past ? null : cuts.gap;
  final at = timeOn(checked, now: state.now);
  return PlaceStatus(
    power: off ? PlacePower.off : PlacePower.on,
    title: switch ((off, past)) {
      (true, false) => 'No power at $name',
      (true, true) => 'Power was off at $name',
      (false, false) when gap != null => 'No cuts reported at $name',
      (false, false) => 'Power is on at $name',
      (false, true) => 'Power was on at $name',
    },
    why: off
        ? cutsWhy(cuts.outages)
        : switch (gap) {
            SheddingGap.group =>
              'Load shedding is on in some areas, maybe here too',
            SheddingGap.schedule => "Couldn't check load shedding",
            null => _ahead(cuts, state.now) ?? 'No cuts reported',
          },
    note: paused
        ? 'EDLCare is paused for now. Last checked $at.'
        : failed
        ? "Couldn't check, last seen $at"
        : old
        ? 'Last seen $at'
        : null,
    action: failed && !paused ? StatusAction.retry : null,
    live: !failed && !paused && (!old || state.check == PowerCheck.checking),
  );
}

/// The load shedding still to come today.
String? _ahead(PlaceCuts cuts, DateTime now) {
  final next = cuts.ahead.firstOrNull;
  return next == null || cutDay(next, now: now) != 'Today'
      ? null
      : '${next.name} today, ${cutHours(next)}';
}
