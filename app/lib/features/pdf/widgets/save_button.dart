import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';

/// Keeps a PDF on the phone until it is tapped again.
class SaveButton extends StatelessWidget {
  const SaveButton({
    required this.saved,
    required this.onPressed,
    this.style,
    super.key,
  });

  final bool saved;
  final VoidCallback onPressed;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) => IconButton(
    style: style,
    tooltip: saved ? 'Saved' : 'Save',
    isSelected: saved,
    icon: const Icon(AppIcons.save),
    selectedIcon: Icon(
      AppIcons.saved,
      color: Theme.of(context).colorScheme.primary,
    ),
    onPressed: onPressed,
  );
}
