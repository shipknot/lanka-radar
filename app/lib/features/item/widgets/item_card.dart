import 'package:flutter/material.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/search_text.dart';
import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/features/item/widgets/highlight.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';

/// An item as a row of a list: what it says in plain words, who published it,
/// and across from them how long is left to apply, that it is new, or its date.
class ItemTile extends StatelessWidget {
  const ItemTile({
    required this.item,
    this.isNew = false,
    this.onTap,
    this.highlight = const [],
    this.line,
    this.showDate = true,
    super.key,
  });

  /// Days left turn orange from here on.
  static const lastDays = 7;

  final FeedItem item;
  final bool isNew;
  final VoidCallback? onTap;

  /// The words a search looked for, picked out in the title.
  final List<String> highlight;

  /// A line of the item's text that a search found its words in. Without one,
  /// words that only the official title has bring that title's line.
  final String? line;

  /// Show the date across from the title; off where every row has the same, and
  /// what matters is whether applications have closed.
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = cardTitle(item);
    return EntryRow(
      icon: TopicLook.of(item).icon,
      title: title,
      span: highlight.isEmpty
          ? null
          : highlighted(
              title,
              highlight,
              strong: TextStyle(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
      detail: cardDetail(item),
      below: switch (line ?? _officialLine()) {
        final line? when line.isNotEmpty => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text.rich(
            highlighted(
              line,
              highlight,
              strong: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: AppText.detail(context).copyWith(height: 1.35),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        _ => null,
      },
      end: _end(colors),
      onTap: onTap,
      onLongPress: () => shareText(context, noticeShare(item)),
    );
  }

  String? _officialLine() {
    final shown = searchWords('${cardTitle(item)} ${cardDetail(item) ?? ''}');
    final unseen = [
      for (final word in highlight)
        if (!shown.contains(' $word')) word,
    ];
    return unseen.isEmpty
        ? null
        : lineAround(displayHeadline(item), unseen) ??
              lineAround(tamilUnderHeadline(item) ?? '', unseen);
  }

  Widget? _end(ColorScheme colors) {
    final today = DateTime.now();
    if (item.closes case final closes?) {
      final left = daysBetween(today, closes);
      if (left >= 0 || !showDate) {
        return EndText(
          daysLeft(closes, today: today),
          color: left >= 0 && left < lastDays ? colors.tertiary : null,
        );
      }
    }
    if (isNew) {
      return EndText('New', color: colors.primary);
    }
    return showDate ? EndText(cardDate(item.published, today: today)) : null;
  }
}
