import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/alerts/holiday_reminders.dart';
import 'package:lanka_radar/core/alerts/notifier.dart';
import 'package:lanka_radar/core/alerts/power_alerts.dart';
import 'package:lanka_radar/core/alerts/weekly_alerts.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_item.dart';

/// Records what would have been posted, instead of posting it.
class FakeNotifier implements Notifier {
  final shown = <List<FeedItem>>[];
  final fuelChanges = <String>[];
  var permissionRequests = 0;
  var allowed = true;

  /// Whether Android lets the app set exact alarms (Alarms & reminders).
  var exactAllowed = true;

  /// The holiday reminders scheduled now.
  var reminders = <HolidayReminder>[];

  /// Whether they were all set again, or only the new ones.
  bool? allSetAgain;

  final powerAlerts = <PowerAlert>[];
  final weekly = <WeeklyAlert>[];

  /// The load shedding reminders scheduled now, and how many times they were
  /// set.
  var cutReminders = <CutReminder>[];
  var cutRemindersSet = 0;

  List<String> get shownIds => [
    for (final batch in shown)
      for (final item in batch) item.id,
  ];

  @override
  Future<void> showItems(List<FeedItem> items) async => shown.add(items);

  @override
  Future<void> showWeekly(List<WeeklyAlert> alerts) async =>
      weekly.addAll(alerts);

  @override
  Future<void> showFuelChange(String changes) async => fuelChanges.add(changes);

  @override
  Future<void> scheduleHolidays(
    List<HolidayReminder> reminders, {
    required bool all,
  }) async {
    this.reminders = reminders;
    allSetAgain = all;
  }

  @override
  Future<void> showPowerAlerts(List<PowerAlert> alerts) async =>
      powerAlerts.addAll(alerts);

  @override
  Future<void> scheduleCutReminders(List<CutReminder> reminders) async {
    cutReminders = reminders;
    cutRemindersSet++;
  }

  @override
  Future<void> requestPermission() async => permissionRequests++;

  @override
  Future<bool> enabled() async => allowed;

  @override
  Future<bool> exactAlarmsAllowed() async => exactAllowed;
}

AlertsRepository fakeAlerts(AppDatabase database, [FakeNotifier? notifier]) =>
    AlertsRepository(database: database, notifier: notifier ?? FakeNotifier());
