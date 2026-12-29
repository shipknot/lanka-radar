import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/choice_pills.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/location.dart';
import 'package:lanka_radar/features/power/cubit/place_cubit.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';
import 'package:lanka_radar/features/power/view/map_picker_page.dart';
import 'package:lanka_radar/features/power/view/region_picker.dart';
import 'package:lanka_radar/features/power/widgets/osm.dart';

/// What happened to a place on its page.
sealed class PlaceOutcome {
  const PlaceOutcome(this.place);

  final Place place;
}

final class PlaceSaved extends PlaceOutcome {
  const PlaceSaved(super.place, {required this.isNew});

  final bool isNew;
}

final class PlaceRemoved extends PlaceOutcome {
  const PlaceRemoved(super.place, this.index);

  /// Where it was in the list, to put it back.
  final int index;
}

/// One place, added or changed as a draft: its name, where it is and its CEB
/// area, kept only on Save.
class PlacePage extends StatelessWidget {
  const PlacePage({required this.locate, super.key});

  /// The page with what it needs.
  static Widget editor(
    PowerCubit power,
    Place place, {
    required bool isNew,
    Locate locate = locatePhone,
  }) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: power),
      BlocProvider(
        create: (context) =>
            PlaceCubit(context.read(), locate, place, isNew: isNew)
              ..loadRegions(),
      ),
    ],
    child: PlacePage(locate: locate),
  );

  /// Names to pick from instead of typing.
  static const names = ['Home', 'Work', 'School', 'Family'];

  final Locate locate;

  @override
  Widget build(BuildContext context) => _PlaceView(locate: locate);
}

class _PlaceView extends StatefulWidget {
  const _PlaceView({required this.locate});

  final Locate locate;

  @override
  State<_PlaceView> createState() => _PlaceViewState();
}

class _PlaceViewState extends State<_PlaceView> {
  late final _name = TextEditingController(
    text: context.read<PlaceCubit>().state.draft.name,
  );
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    final cubit = context.read<PlaceCubit>();
    final place = cubit.trySave();
    if (place == null) {
      unawaited(HapticFeedback.mediumImpact());
      return;
    }
    setState(() => _saving = true);
    await context.read<PowerCubit>().save(place);
    navigator.pop(PlaceSaved(place, isNew: cubit.state.isNew));
  }

  Future<void> _remove() async {
    final navigator = Navigator.of(context);
    final power = context.read<PowerCubit>();
    final place = context.read<PlaceCubit>().state.original!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.remove),
        title: Text('Remove ${place.name}?'),
        content: const Text("You'll stop seeing its power cuts."),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure ?? false) {
      final index = await power.remove(place.id);
      navigator.pop(PlaceRemoved(place, index));
    }
  }

  Future<void> _pickOnMap() async {
    final cubit = context.read<PlaceCubit>();
    final draft = cubit.state.draft;
    final point = await Navigator.of(context).push(
      MapPickerPage.route(
        locate: widget.locate,
        initial: draft.point,
        name: draft.name.trim().isEmpty ? 'the place' : draft.name.trim(),
      ),
    );
    if (point != null) {
      cubit.setPoint(point);
    }
  }

  void _pickName(int index) {
    final name = PlacePage.names[index];
    _name.text = name;
    context.read<PlaceCubit>().rename(name);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<PlaceCubit, PlaceState>(
    builder: (context, state) => PopScope(
      canPop: !state.changed || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          return;
        }
        final navigator = Navigator.of(context);
        if (await _discard(context)) {
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            icon: const Icon(AppIcons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(state.isNew ? 'New place' : 'Edit place'),
          actions: [
            if (!state.isNew)
              IconButton(
                tooltip: 'Remove place',
                icon: const Icon(AppIcons.remove),
                onPressed: () => unawaited(_remove()),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _NameField(
                controller: _name,
                autofocus: state.isNew,
                error: state.nameError,
                attempts: state.attempts,
                onChanged: context.read<PlaceCubit>().rename,
              ),
            ),
            const SizedBox(height: 6),
            ChoicePills(
              labels: PlacePage.names,
              selected: PlacePage.names.indexOf(state.draft.name.trim()),
              onSelected: _pickName,
            ),
            const SizedBox(height: 14),
            _Location(
              state: state,
              onPick: () => unawaited(_pickOnMap()),
              onLocate: () => unawaited(context.read<PlaceCubit>().locate()),
            ),
            const SizedBox(height: 14),
            _Area(state: state),
          ],
        ),
        bottomNavigationBar: _SaveBar(
          label: state.isNew ? 'Add place' : 'Save changes',
          saving: _saving,
          onSave: () => unawaited(_save()),
        ),
      ),
    ),
  );

  static Future<bool> _discard(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard changes?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Discard'),
            ),
          ],
        ),
      ) ??
      false;
}

/// The place's name: a labelled field, focused on a new place, that shakes
/// and says so when Save finds it empty.
class _NameField extends StatefulWidget {
  const _NameField({
    required this.controller,
    required this.autofocus,
    required this.error,
    required this.attempts,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool autofocus;
  final String? error;
  final int attempts;
  final ValueChanged<String> onChanged;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField>
    with SingleTickerProviderStateMixin {
  late final _shake = AnimationController(vsync: this, duration: Motion.long);

  @override
  void didUpdateWidget(_NameField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final triedAgain = widget.attempts != oldWidget.attempts;
    if (triedAgain &&
        widget.error != null &&
        !MediaQuery.disableAnimationsOf(context)) {
      unawaited(_shake.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _shake,
    // Three quick swings that settle, like a head shake.
    builder: (context, child) => Transform.translate(
      offset: Offset(
        math.sin(_shake.value * math.pi * 6) * 10 * (1 - _shake.value),
        0,
      ),
      child: child,
    ),
    child: TextField(
      controller: widget.controller,
      autofocus: widget.autofocus && widget.controller.text.isEmpty,
      decoration: InputDecoration(
        labelText: 'Name',
        hintText: 'Home, office or school',
        errorText: widget.error,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        // Not an outline, whose label would sit on the field's edge.
        border: UnderlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
      style: AppText.row(context),
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      inputFormatters: [LengthLimitingTextInputFormatter(30)],
      onChanged: widget.onChanged,
    ),
  );
}

/// Where the place is: the two ways to set it, then a small map of it.
class _Location extends StatelessWidget {
  const _Location({
    required this.state,
    required this.onPick,
    required this.onLocate,
  });

  final PlaceState state;
  final VoidCallback onPick;
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Heading('Where it is'),
      AnimatedSwitcher(
        duration: Motion.of(context, Motion.medium),
        child: switch (state.draft.point) {
          null => Column(
            children: [
              EntryRow(
                icon: AppIcons.myLocation,
                title: 'Use my location',
                end: state.locating ? const _Busy() : null,
                onTap: state.locating ? null : onLocate,
              ),
              EntryRow(
                icon: AppIcons.mapPin,
                title: 'Pick on map',
                onTap: onPick,
              ),
            ],
          ),
          final point => _MapPreview(
            key: ValueKey(point),
            point: point,
            onChange: onPick,
          ),
        },
      ),
      _Problem(switch (state.failure) {
        null => state.pointError,
        final failure => locateMessage(failure),
      }),
    ],
  );
}

/// The place on a small map, and a button to move it.
class _MapPreview extends StatelessWidget {
  const _MapPreview({required this.point, required this.onChange, super.key});

  final GeoPoint point;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final center = latLng(point);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: 190,
          child: Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: MapPickerPage.closeZoom,
                  backgroundColor: colors.surfaceContainerHigh,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: const [OsmTileLayer(), OsmAttribution()],
              ),
              const Center(child: PlacePin(size: 40)),
              // Top right, so the map credit along the bottom stays readable.
              Positioned(
                right: 10,
                top: 6,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    backgroundColor: colors.surface,
                    foregroundColor: colors.onSurface,
                  ),
                  onPressed: onChange,
                  icon: Icon(AppIcons.edit, size: 17, color: colors.primary),
                  label: const Text('Change'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The electricity board's area the place is in, which decides whose cuts are
/// read, and its load shedding group once that is known.
class _Area extends StatelessWidget {
  const _Area({required this.state});

  final PlaceState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlaceCubit>();
    final PlaceState(:draft, :original, :provinces, :provinceAreas) = state;
    final moved =
        draft.point != original?.point || draft.area != original?.area;
    final group = moved
        ? null
        : context.read<PowerCubit>().state.cutsAt(draft)?.group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('CEB area'),
        RegionRow(
          icon: AppIcons.mapSheet,
          label: 'Province',
          picked: draft.province,
          options: provinces,
          loading: provinces == null && !state.regionsFailed,
          onPicked: (province) => unawaited(cubit.pickProvince(province)),
        ),
        RegionRow(
          icon: AppIcons.power,
          label: 'Area',
          picked: draft.area,
          options: provinceAreas,
          loading:
              draft.province != null &&
              provinceAreas == null &&
              !state.regionsFailed,
          onPicked: cubit.pickArea,
        ),
        if (group != null)
          EntryRow(
            icon: AppIcons.hours,
            title: 'Group $group',
            detail: 'Load shedding',
          ),
        if (state.regionsFailed)
          EntryRow(
            icon: AppIcons.warning,
            title: "EDLCare isn't answering",
            detail: 'Tap to try again',
            onTap: () => unawaited(cubit.loadRegions()),
          ),
        _Problem(state.areaError),
      ],
    );
  }
}

/// What Save found missing, or why the phone couldn't be located; nothing
/// without one.
class _Problem extends StatelessWidget {
  const _Problem(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return RevealSwitcher(
      child: switch (text) {
        null => const SizedBox(width: double.infinity),
        final text => Padding(
          key: ValueKey(text),
          padding: const EdgeInsets.fromLTRB(pageMargin, 6, pageMargin, 4),
          child: Row(
            children: [
              Icon(AppIcons.info, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: AppText.detail(
                    context,
                  ).copyWith(fontSize: 14.3, color: color),
                ),
              ),
            ],
          ),
        ),
      },
    );
  }
}

class _Busy extends StatelessWidget {
  const _Busy({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 18,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}

/// The one primary action, always in reach of the thumb.
class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.label,
    required this.saving,
    required this.onSave,
  });

  final String label;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: FilledButton(
        onPressed: saving ? null : onSave,
        child: AnimatedSwitcher(
          duration: Motion.of(context, Motion.short),
          child: saving
              ? const _Busy(key: ValueKey('saving'))
              : Text(label, key: const ValueKey('label')),
        ),
      ),
    ),
  );
}
