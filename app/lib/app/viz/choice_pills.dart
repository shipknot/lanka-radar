import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';

/// A row of names, one of them picked. Scrolls sideways when they don't fit.
class ChoicePills extends StatelessWidget {
  const ChoicePills({
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.dots = const {},
    this.padding = const EdgeInsets.symmetric(horizontal: pageMargin),
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  /// The names with an orange dot, and what it says to a screen reader, such as
  /// "No power".
  final Map<int, String> dots;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: Row(
      spacing: 7,
      children: [
        for (final (index, label) in labels.indexed)
          _Pill(
            label: label,
            selected: index == selected,
            dot: dots[index],
            onTap: () => onSelected(index),
          ),
      ],
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.dot,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final String? dot;
  final VoidCallback onTap;

  /// Brings the pill in from the edge, and with it the next ones.
  void _center(BuildContext context) => unawaited(
    Scrollable.of(context).position.ensureVisible(
      context.findRenderObject()!,
      alignment: 0.5,
      duration: Motion.of(context, Motion.medium),
      curve: Curves.easeOutCubic,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: dot,
      // A finger needs more than the pill's own height.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _center(context);
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.short),
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: ShapeDecoration(
              color: selected
                  ? colors.onSurface
                  : colors.surfaceContainerLowest,
              shape: const StadiumBorder(),
            ),
            child: Row(
              spacing: 7,
              children: [
                if (dot != null)
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      // The pill picked is as dark as the page is light.
                      color: selected
                          ? colors.tertiaryContainer
                          : colors.tertiary,
                      shape: BoxShape.circle,
                    ),
                  ),
                Text(
                  label,
                  style: AppText.row(context).copyWith(
                    fontSize: 14.5,
                    color: selected ? colors.surface : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
