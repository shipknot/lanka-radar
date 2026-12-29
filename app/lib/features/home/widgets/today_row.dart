import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/format/outages.dart';
import 'package:lanka_radar/features/home/today_plan.dart';
import 'package:lanka_radar/features/home/today_words.dart';
import 'package:lanka_radar/features/home/widgets/each_minute.dart';
import 'package:lanka_radar/features/item/widgets/item_card.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';

/// Something else that is on, new or coming, in a row.
class TodayRow extends StatelessWidget {
  const TodayRow(
    this.entry, {
    required this.today,
    required this.now,
    required this.onTap,
    this.onLongPress,
    super.key,
  });

  final TodayEntry entry;
  final DateTime today;

  /// The clock, for what counts by the minute.
  final DateTime Function() now;
  final VoidCallback onTap;

  /// Notices share themselves.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return switch (entry) {
      // Under a heading that says whether they are new.
      Closing(:final item) ||
      NoticeEntry(:final item) => ItemTile(item: item, onTap: onTap),
      CutNow(:final cuts) => EachMinute(
        now: now,
        builder: (context, now) => EntryRow(
          icon: AppIcons.powerOff,
          iconColor: colors.tertiary,
          title: 'No power at ${cuts.place.name}',
          detail: offLine(cuts, now: now) ?? cutsWhy(cuts.outages),
          onTap: onTap,
          onLongPress: onLongPress,
        ),
      ),
      final CutAhead ahead => EntryRow(
        icon: AppIcons.power,
        iconColor: colors.tertiary,
        title: cutAheadTitle(ahead),
        below: _Detail(cutAheadWhen(ahead, now: today)),
        onTap: onTap,
      ),
      final PriceChange price => EntryRow(
        icon: price.line.icon,
        title: priceTitle(price),
        below: _Detail(
          [
            // The dollar's title says since when.
            if (price.line.steps) priceSince(price, today: today),
            if (price.others.isNotEmpty) alsoChanged(price),
          ].join('. '),
        ),
        end: Text(amount(price.line.price), style: AppText.value(context)),
        onTap: onTap,
        onLongPress: onLongPress,
      ),
      MoreClosing(:final count) => EntryRow(
        icon: AppIcons.days,
        title: moreClosing(count),
        mark: Icon(AppIcons.next, size: 16, color: colors.onSurfaceVariant),
        onTap: onTap,
      ),
      final DaysOff off => EntryRow(
        icon: holidayIcon(off.holidays.first.name),
        title: daysOffName(off),
        detail: daysOffWhen(off),
        end: EndText(inDays(off.day, today: today), color: colors.primary),
        onTap: onTap,
      ),
      ExamAhead(:final exam) => EntryRow(
        icon: AppIcons.exams,
        title: exam.name,
        detail: examWhen(exam, today: today),
        onTap: onTap,
        onLongPress: onLongPress,
      ),
      final NewInGazette gazette => EntryRow(
        icon: AppIcons.jobs,
        title: newInGazette(gazette),
        detail: gazetteOf(gazette.week, today: today),
        onTap: onTap,
      ),
    };
  }
}

/// What a row adds, whole: large text can take it past the two lines that a
/// row's detail has.
class _Detail extends StatelessWidget {
  const _Detail(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(text, style: AppText.detail(context)),
        );
}
