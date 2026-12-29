import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';
import 'package:lanka_radar/features/power/place_look.dart';

/// The places watched, each opening its page, and the way to add one.
class PlacesList extends StatelessWidget {
  const PlacesList({
    required this.state,
    required this.onOpen,
    required this.onAdd,
    required this.onShare,
    super.key,
  });

  final PowerState state;
  final ValueChanged<Place> onOpen;

  /// Null when there is no room for another place.
  final VoidCallback? onAdd;

  /// Shares the cut at a place.
  final ValueChanged<PlaceCuts> onShare;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final places = state.setup!.places;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          'Places',
          note: places.length < PowerSetup.most
              ? null
              : '${PowerSetup.most} at most',
        ),
        for (final place in places)
          EntryRow(
            icon: placeLook(place.name).tones,
            title: place.name,
            detail: place.ready ? place.area!.name : 'Not finished',
            end: state.isOff(place)
                ? EndText('No power', color: colors.tertiary)
                : state.wasOff(place)
                ? const EndText('Was off')
                : Icon(AppIcons.next, size: 16, color: colors.onSurfaceVariant),
            onTap: () => onOpen(place),
            onLongPress: state.isOff(place)
                ? () => onShare(state.cutsAt(place)!)
                : null,
          ),
        if (onAdd case final onAdd?) _Add(onTap: onAdd),
      ],
    );
  }
}

class _Add extends StatelessWidget {
  const _Add({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: pageMargin,
            vertical: 11,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(AppIcons.add, size: 18, color: colors.primary),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  'Add a place',
                  style: AppText.row(context).copyWith(color: colors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
