import 'dart:async';
import 'dart:isolate';

import 'package:flutter/widgets.dart';
import 'package:lanka_radar/app/app.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/licenses.dart';
import 'package:lanka_radar/app/notification_router.dart';
import 'package:lanka_radar/background.dart';
import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/alerts/notifier.dart';
import 'package:lanka_radar/core/data/data_branch.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';
import 'package:lanka_radar/core/home_screen_widget.dart';
import 'package:lanka_radar/core/pdf_store.dart';

/// The splash stays at most this long for the widget tap that opened the app.
const _widgetWait = Duration(milliseconds: 300);

/// Shows the first screen before anything it doesn't need: the notifications
/// and the background sync are set up once it is there.
void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final database = AppDatabase();
  final feed = FeedRepository(
    database: database,
    remote: DataBranch(),
    apart: Isolate.run,
  );
  final now = NowRepository(
    database: database,
    ceypetco: Ceypetco(),
    cbsl: Cbsl(),
    market: CbslMarket(),
    edl: EdlCare(),
  );
  final tabs = TabSelection();
  final router = NotificationRouter(feed, tabs);
  final notifier = LocalNotifier(
    onTap: (payload) => unawaited(router.open(payload)),
  );

  // Built behind the splash meanwhile, so a widget tap opens on its tab
  // instead of flashing Today first.
  binding.deferFirstFrame();
  final fromWidget = HomeScreenWidget.launchedWith().then((link) {
    tabs.value = tabFromWidget(link) ?? tabs.value;
  });
  unawaited(
    fromWidget
        .timeout(_widgetWait, onTimeout: () {})
        .whenComplete(binding.allowFirstFrame),
  );
  runApp(
    LankaRadarApp(
      feed: feed,
      now: now,
      alerts: AlertsRepository(database: database, notifier: notifier),
      pdfs: PdfStore(database: database),
      tabs: tabs,
      navigatorKey: router.navigatorKey,
    ),
  );
  unawaited(
    binding.waitUntilFirstFrameRasterized.then(
      (_) => _settleIn(router, notifier),
    ),
  );
}

/// What a running app needs but its first screen doesn't.
Future<void> _settleIn(
  NotificationRouter router,
  LocalNotifier notifier,
) async {
  HomeScreenWidget.taps.listen((link) {
    if (tabFromWidget(link) case final tab?) {
      router.showTab(tab);
    }
  });
  await router.open(await notifier.launchPayload());
  await scheduleBackgroundSync();
}
