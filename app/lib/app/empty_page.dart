import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';

/// A page with nothing to show: what is missing, what to do about it, and the
/// buttons for that, if any.
class EmptyPage extends StatelessWidget {
  const EmptyPage({
    required this.icon,
    required this.title,
    required this.hint,
    this.actions = const [],
    super.key,
  });

  final TwoTone icon;
  final String title;
  final String hint;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(40, 24, 40, 40),
        child: Column(
          children: [
            RoundIcon(
              icon,
              size: 64,
              iconSize: 32,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: AppText.heading(context).copyWith(fontSize: 17),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              hint,
              style: AppText.detail(
                context,
              ).copyWith(fontSize: 14.3, height: 1.35),
              textAlign: TextAlign.center,
            ),
            if (actions.isNotEmpty) const SizedBox(height: 14),
            for (final action in actions)
              Padding(padding: const EdgeInsets.only(top: 6), child: action),
          ],
        ),
      ),
    );
  }
}
