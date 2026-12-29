import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';

/// The icon of a cut, by why the power is off.
TwoTone cutIcon(Outage outage) => switch (outage.reason?.toLowerCase()) {
  null || 'load shedding' => AppIcons.powerOff,
  final reason when reason.contains('way leaves') => AppIcons.trees,
  _ => AppIcons.repairs,
};
