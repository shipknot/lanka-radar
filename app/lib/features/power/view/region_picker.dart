import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/prices/widgets/place_picker.dart';

/// The province or area picked; a tap picks another from a sheet.
class RegionRow extends StatelessWidget {
  const RegionRow({
    required this.icon,
    required this.label,
    required this.picked,
    required this.options,
    required this.onPicked,
    this.loading = false,
    super.key,
  });

  final TwoTone icon;
  final String label;
  final CebRegion? picked;

  /// Null while there is nothing to pick from.
  final List<CebRegion>? options;
  final ValueChanged<CebRegion> onPicked;

  /// The options are on their way.
  final bool loading;

  Future<void> _pick(BuildContext context, List<CebRegion> options) async {
    final name = await pickPlace(
      context,
      title: label,
      places: [for (final option in options) option.name],
      chosen: picked?.name ?? '',
    );
    if (name != null) {
      onPicked(options.firstWhere((option) => option.name == name));
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = this.options;
    final ready = options != null && options.isNotEmpty;
    final colors = Theme.of(context).colorScheme;
    return EntryRow(
      icon: icon,
      iconColor: ready || picked != null ? null : colors.onSurfaceVariant,
      title: picked?.name ?? label,
      detail: picked == null ? 'Not picked' : label,
      end: loading
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : ready
          ? Icon(AppIcons.next, size: 16, color: colors.onSurfaceVariant)
          : null,
      onTap: ready ? () => _pick(context, options) : null,
    );
  }
}
