import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/notification_router.dart';
import 'package:lanka_radar/core/alerts/notifier.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';

import '../helpers/fake_branch.dart';

void main() {
  // The router asks for its navigator's state, which needs the binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a holiday reminder opens the month of the holiday', () async {
    final database = memoryDatabase();
    addTearDown(database.close);
    late DateTime now;
    final tabs = TabSelection();
    final router = NotificationRouter(
      FeedRepository(database: database, remote: FakeBranch().branch),
      tabs,
      now: () => now,
    );

    for (final tapped in [
      // The evening before, when it comes, or on the day.
      DateTime(2026, 12, 31, 19, 5),
      DateTime(2027, 1, 1, 7),
    ]) {
      now = tapped;
      await router.open(holidaysPayload);
      expect(tabs.value, HomeTab.dates);
      expect(tabs.take(), DatesRequest(DateTime(2027)));
    }
  });
}
