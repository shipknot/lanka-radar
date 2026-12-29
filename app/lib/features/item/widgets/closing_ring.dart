import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/viz/days_ring.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/core/format/dates.dart';

/// The days left to apply for a job or an exam, of those there were from the
/// day it was [published] to the day it [closes].
class ClosingRing extends StatelessWidget {
  const ClosingRing({
    required this.published,
    required this.closes,
    required this.today,
    super.key,
  });

  final DateTime published;
  final DateTime closes;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final left = daysBetween(today, closes);
    final all = daysBetween(published, closes);
    return Semantics(
      label: daysLeft(closes, today: today),
      excludeSemantics: true,
      child: DaysRing(days: left, share: all > 0 ? left / all : 0),
    );
  }
}

/// The job or exam that closes first, as it leads a screen.
class ClosingWords extends StatelessWidget {
  const ClosingWords(this.item, {required this.today, super.key});

  final FeedItem item;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final closes = item.closes!;
    return LeadWords(
      mark: ClosingRing(
        published: item.published,
        closes: closes,
        today: today,
      ),
      title: cardTitle(item),
      lines: [
        if (cardDetail(item) case final who?) LeadLine(who),
        LeadLine(
          applyBy(closes, today: today),
          color: Theme.of(context).colorScheme.tertiary,
        ),
      ],
    );
  }
}
