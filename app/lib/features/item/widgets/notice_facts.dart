import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/titles/issuers.dart';

/// Who published a notice, when and under what number, each on a line of its
/// own.
class NoticeFacts extends StatelessWidget {
  const NoticeFacts({required this.item, required this.today, super.key});

  final FeedItem item;
  final DateTime today;

  /// Room for the longest name, so the facts stay under each other.
  static const _nameWidth = 104.0;

  @override
  Widget build(BuildContext context) {
    // Large text needs the whole width for a fact, under its name.
    final under = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Padding(
      padding: const EdgeInsets.fromLTRB(pageMargin, 18, pageMargin, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: under ? 12 : 6,
        children: [
          for (final (name, fact) in factsOf(item, today: today))
            _Fact(name: name, fact: fact, under: under),
        ],
      ),
    );
  }
}

/// What is known about [item] besides its titles, by name.
List<(String, String)> factsOf(FeedItem item, {required DateTime today}) {
  final FeedItem(:issuer, :published, :effective, :closes, :data) = item;
  final number = data['number'];
  final page = data['page'];
  return [
    if (issuerName(issuer) case final name?) ('From', name),
    if (listedAs(issuer) case final text?) ('Listed as', text),
    ('Published', longDate(published, today: today)),
    if (number is String)
      ('Gazette', page is int ? '$number, page $page' : number),
    if (effective != null && effective != published)
      ('Applies from', longDate(effective, today: today)),
    if (closes != null && daysBetween(today, closes) < 0)
      ('Closed', longDate(closes, today: today)),
  ];
}

class _Fact extends StatelessWidget {
  const _Fact({required this.name, required this.fact, required this.under});

  final String name;
  final String fact;
  final bool under;

  @override
  Widget build(BuildContext context) {
    final quiet = AppText.detail(context).copyWith(fontSize: 14.3);
    final said = Text(
      fact,
      style: quiet.copyWith(color: Theme.of(context).colorScheme.onSurface),
    );
    return MergeSemantics(
      child: under
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: quiet),
                said,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: NoticeFacts._nameWidth,
                  child: Text(name, style: quiet),
                ),
                Expanded(child: said),
              ],
            ),
    );
  }
}
