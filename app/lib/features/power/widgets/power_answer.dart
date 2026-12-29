import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/place_status.dart';
import 'package:lanka_radar/features/power/widgets/off_bar.dart';

/// Whether the place shown has power, in large words, why, and how far a cut
/// there has come.
class PowerAnswer extends StatelessWidget {
  const PowerAnswer({
    required this.status,
    required this.cuts,
    required this.now,
    required this.onAction,
    this.onLongPress,
    super.key,
  });

  final PlaceStatus status;

  /// Null while the place isn't set up.
  final PlaceCuts? cuts;
  final DateTime now;

  /// What [PlaceStatus.action] does.
  final VoidCallback onAction;
  final VoidCallback? onLongPress;

  static TextStyle large(BuildContext context) => AppText.hero(
    context,
  ).copyWith(fontSize: 27, height: 1.2, letterSpacing: -0.54);

  @override
  Widget build(BuildContext context) {
    final PlaceStatus(:title, :why, :note, :action) = status;
    final cuts = this.cuts;
    final quiet = AppText.detail(context).copyWith(fontSize: 15.5);
    return InkWell(
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(pageMargin, 10, pageMargin, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedSwitcher(
              duration: Motion.of(context, Motion.medium),
              transitionBuilder: fadeRise,
              layoutBuilder: _fromTheStart,
              child: MergeSemantics(
                key: ValueKey((title, why)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(title, style: large(context)),
                    ),
                    if (why != null) ...[
                      const SizedBox(height: 3),
                      Text(why, style: quiet),
                    ],
                  ],
                ),
              ),
            ),
            if (cuts?.off != null) ...[
              const SizedBox(height: 11),
              OffBar(cuts: cuts!, now: now),
            ],
            if (note != null) ...[
              const SizedBox(height: 12),
              Text(note, style: quiet),
            ],
            if (action != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: switch (action) {
                  StatusAction.finish => FilledButton(
                    onPressed: onAction,
                    child: Text(action.label),
                  ),
                  StatusAction.retry => FilledButton.tonal(
                    onPressed: onAction,
                    child: Text(action.label),
                  ),
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Widget _fromTheStart(Widget? current, List<Widget> before) =>
      Stack(children: [...before, ?current]);
}
