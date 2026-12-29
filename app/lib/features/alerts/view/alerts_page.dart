import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/alerts/alert_switches.dart';
import 'package:lanka_radar/core/alerts/holiday_reminders.dart';
import 'package:lanka_radar/core/alerts/quiet_hours.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/system_settings.dart';
import 'package:lanka_radar/features/alerts/cubit/alerts_cubit.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';

/// The alert switches, quiet hours, and the battery settings with when the
/// background sync last ran.
class AlertsPage extends StatelessWidget {
  const AlertsPage({this.settings = const SystemSettings(), super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (context) => const AlertsPage());

  /// A background sync older than this suggests Android is holding it back.
  static const syncLate = Duration(hours: 6);

  final SystemSettings settings;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AlertsCubit(context.read(), context.read())..load(),
      child: _AlertsView(settings: settings),
    );
  }
}

class _AlertsView extends StatefulWidget {
  const _AlertsView({required this.settings});

  final SystemSettings settings;

  @override
  State<_AlertsView> createState() => _AlertsViewState();
}

class _AlertsViewState extends State<_AlertsView> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<AlertsCubit>();
    // Back from Android's settings, notifications may be allowed now.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(cubit.load()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Alerts')),
    body: BlocBuilder<AlertsCubit, AlertsState>(
      builder: (context, state) => state.loaded
          ? ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                if (!state.notificationsAllowed || state.remindersMayBeLate)
                  _Problems(state: state, settings: widget.settings),
                const Heading('Topics'),
                for (final alert in topicSwitches)
                  _AlertRow(alert: alert, on: state.on.contains(alert)),
                const SizedBox(height: 12),
                const Heading('Gazettes'),
                for (final alert in gazetteSwitches)
                  _AlertRow(alert: alert, on: state.on.contains(alert)),
                const SizedBox(height: 12),
                const Heading('Quiet hours'),
                ..._quietHours(context, state.quiet),
                const SizedBox(height: 12),
                const Heading('Background'),
                _BatteryRow(
                  lastSync: state.lastSync,
                  onTap: () => unawaited(widget.settings.openApp()),
                ),
              ],
            )
          : const SizedBox.shrink(),
    ),
  );

  List<Widget> _quietHours(BuildContext context, QuietHours quiet) {
    final cubit = context.read<AlertsCubit>();
    return [
      _SwitchRow(
        icon: AppIcons.night,
        title: 'Hold alerts',
        detail: !quiet.on
            ? null
            : quiet.start == quiet.end
            ? 'Pick two different times'
            : 'Notices come after ${clock(quiet.end)}, '
                  'power cuts are left out',
        on: quiet.on,
        onChanged: (on) =>
            unawaited(cubit.setQuietHours(quiet.copyWith(on: on))),
      ),
      _HoursRow(
        quiet: quiet,
        onPicked: (picked) => unawaited(cubit.setQuietHours(picked)),
      ),
    ];
  }
}

/// What keeps alerts from coming, or from coming on time; each opens the page
/// of Android's settings that helps.
class _Problems extends StatelessWidget {
  const _Problems({required this.state, required this.settings});

  final AlertsState state;
  final SystemSettings settings;

  @override
  Widget build(BuildContext context) => Panel(
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      children: [
        if (!state.notificationsAllowed)
          OpenRow(
            icon: AppIcons.alertsOff,
            name: 'Notifications are off',
            detail: 'Allow them to get alerts',
            mark: AppIcons.leave,
            onTap: () => unawaited(settings.openNotifications()),
          ),
        if (state.remindersMayBeLate)
          OpenRow(
            icon: AppIcons.reminders,
            name: 'Reminders may be late',
            detail: 'Allow alarms to get them on time',
            mark: AppIcons.leave,
            onTap: () => unawaited(settings.openAlarms()),
          ),
      ],
    ),
  );
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert, required this.on});

  final AlertSwitch alert;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final (icon, detail) = _look(alert);
    return _SwitchRow(
      icon: icon,
      title: alert.label,
      detail: detail,
      on: on,
      onChanged: (on) =>
          unawaited(context.read<AlertsCubit>().setSwitch(alert, on: on)),
    );
  }

  /// Its icon, and a few words where the name doesn't say enough.
  static (TwoTone, String?) _look(AlertSwitch alert) => switch (alert) {
    AlertSwitch.prices => (TopicLook.prices.icon, 'Fuel, gas and price orders'),
    AlertSwitch.exams => (TopicLook.exams.icon, null),
    AlertSwitch.jobs => (TopicLook.jobs.icon, null),
    AlertSwitch.rates => (TopicLook.rates.icon, 'When it moves 2% in a week'),
    AlertSwitch.holidays => (
      TopicLook.holiday.icon,
      'At ${clock(reminderHour * 60)} the evening before',
    ),
    AlertSwitch.power => (AppIcons.powerOff, 'At the places you added'),
    AlertSwitch.taxes => (TopicLook.taxes.icon, null),
    AlertSwitch.energy => (TopicLook.energy.icon, null),
    AlertSwitch.labour => (TopicLook.labour.icon, null),
    AlertSwitch.elections => (TopicLook.elections.icon, 'There are many'),
  };
}

/// A switch with its icon, which goes quiet with it.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.on,
    required this.onChanged,
    this.detail,
  });

  final TwoTone icon;
  final String title;
  final String? detail;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: pageMargin),
    horizontalTitleGap: 13,
    minVerticalPadding: 11,
    minTileHeight: 58,
    secondary: RoundIcon(
      icon,
      color: on ? null : Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    title: Text(title, style: AppText.row(context)),
    subtitle: switch (detail) {
      null => null,
      final detail => Text(detail, style: AppText.detail(context)),
    },
    value: on,
    onChanged: onChanged,
  );
}

/// The quiet hours in one line; a tap picks the start, then the end.
class _HoursRow extends StatelessWidget {
  const _HoursRow({required this.quiet, required this.onPicked});

  final QuietHours quiet;
  final ValueChanged<QuietHours> onPicked;

  Future<void> _pick(BuildContext context) async {
    final start = await _time(
      context,
      quiet.start,
      help: 'Quiet from',
      confirm: 'Next',
    );
    if (start == null || !context.mounted) {
      return;
    }
    final end = await _time(context, quiet.end, help: 'Quiet until');
    if (end != null) {
      onPicked(quiet.copyWith(start: start, end: end));
    }
  }

  /// Minutes after midnight, picked on a 24-hour clock like the rest of the
  /// app.
  static Future<int?> _time(
    BuildContext context,
    int minutes, {
    required String help,
    String? confirm,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      helpText: help,
      confirmText: confirm,
      switchToInputEntryModeIcon: const Icon(AppIcons.keyboard),
      switchToTimerEntryModeIcon: const Icon(AppIcons.clock),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: quiet.on ? 1 : 0.5,
    child: OpenRow(
      icon: AppIcons.hours,
      name: '${clock(quiet.start)} to ${clock(quiet.end)}',
      mark: AppIcons.edit,
      onTap: quiet.on ? () => unawaited(_pick(context)) : null,
    ),
  );
}

/// When the background sync last ran, which Android's battery settings decide.
class _BatteryRow extends StatelessWidget {
  const _BatteryRow({required this.lastSync, required this.onTap});

  final DateTime? lastSync;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OpenRow(
    icon: AppIcons.battery,
    name: 'Battery settings',
    detail: _detail(DateTime.now()),
    mark: AppIcons.leave,
    onTap: onTap,
  );

  String _detail(DateTime now) {
    final time = lastSync;
    if (time == null) {
      return 'No background sync yet';
    }
    final last = dayTime(time, today: now);
    return now.difference(time) > AlertsPage.syncLate
        ? 'Last sync $last. Allow all battery use if alerts come late.'
        : 'Last sync $last';
  }
}
