import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/features/notices/view/week_page.dart';

import '../../../helpers/fake_branch.dart';

void main() {
  test("a week has its gazette's notices in the order of its pages", () {
    FeedItem post(String id, String week, int page) => FeedItem.fromJson(
      notice(id, week, headline: 'Post of $id', page: page),
    );

    final notices = weekNotices([
      FeedItem.fromJson(item('gazette-2510-20', '2026-10-09')),
      post('Clerk', '2026-10-09', 12),
      post('Cook', '2026-10-09', 4),
      post('Driver', '2026-10-02', 4),
    ], DateTime(2026, 10, 9));

    expect([for (final notice in notices) notice.id], ['Cook', 'Clerk']);
  });
}
