import 'package:flutter/material.dart';

/// Which way a value moved: orange up (a price rising), teal down, with how
/// much ("15", "0.4%").
class Trend extends StatelessWidget {
  const Trend({required this.change, required this.text, super.key});

  final double change;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = change > 0 ? colors.tertiary : colors.primary;
    if (change == 0) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          change > 0 ? Icons.arrow_upward : Icons.arrow_downward,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 2),
        Text(
          text,
          style: theme.textTheme.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// A titled group on a tab, with an optional note across from the title.
class Section extends StatelessWidget {
  const Section({
    required this.title,
    required this.children,
    this.note,
    this.card = true,
    super.key,
  });

  final String title;
  final String? note;
  final List<Widget> children;

  /// Whether the children sit in one card (rows) or stand alone (cards).
  final bool card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
              if (note case final note?)
                Text(
                  note,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        if (card)
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0) const Divider(height: 1, indent: 16),
                  child,
                ],
              ],
            ),
          )
        else
          ...children,
      ],
    );
  }
}
