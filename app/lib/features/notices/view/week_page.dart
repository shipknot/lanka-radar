import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/core/alerts/weekly_alerts.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/item/widgets/item_card.dart';

/// A weekly gazette's notices, as its notification counted them: the vacancies,
/// then the examinations, in the order the gazette prints them.
class WeekPage extends StatelessWidget {
  const WeekPage({required this.week, super.key});

  static Route<void> route(DateTime week) =>
      MaterialPageRoute(builder: (context) => WeekPage(week: week));

  /// The gazette's date.
  final DateTime week;

  static const _groups = [('Vacancies', 'jobs'), ('Examinations', 'exams')];

  @override
  Widget build(BuildContext context) {
    final feed = context.read<FeedRepository>();
    return Scaffold(
      appBar: AppBar(
        title: Text('Gazette of ${cardDate(week, today: DateTime.now())}'),
      ),
      body: StreamBuilder<List<FeedItem>>(
        stream: feed.watchItems(),
        builder: (context, snapshot) {
          final items = snapshot.data;
          if (items == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final notices = weekNotices(items, week);
          return CustomScrollView(
            slivers: [
              for (final (title, topic) in _groups)
                ..._group(title, [
                  for (final item in notices)
                    if (item.topic == topic) item,
                ]),
              const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
            ],
          );
        },
      ),
    );
  }

  static List<Widget> _group(String title, List<FeedItem> notices) => [
    if (notices.isNotEmpty) ...[
      SliverToBoxAdapter(child: Heading(title)),
      SliverList.builder(
        itemCount: notices.length,
        itemBuilder: (context, index) => ItemTile(
          item: notices[index],
          showDate: false,
          onTap: () => unawaited(
            Navigator.of(context).push(ItemPage.route(notices[index])),
          ),
        ),
      ),
    ],
  ];
}

/// The weekly gazette notices of [week], in the gazette's page order.
List<FeedItem> weekNotices(List<FeedItem> items, DateTime week) => [
  for (final item in items)
    if (item.source == 'weekly' && weekOf(item) == week) item,
]..sort((a, b) => pageOf(a).compareTo(pageOf(b)));
