import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/calendar.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/features/dates/date_events.dart';
import 'package:lanka_radar/features/dates/date_words.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';
import 'package:lanka_radar/features/dates/widgets/date_row.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';

/// Opens what is known about [entries], which are on one day: the one there is,
/// or a list to pick from.
void showDates(
  BuildContext context,
  List<DateEntry> entries, {
  required DateTime day,
  required DateTime today,
  required AddToCalendar addToCalendar,
}) {
  void show(DateEntry entry) =>
      _showDate(context, entry, today: today, addToCalendar: addToCalendar);
  if (entries.length == 1) {
    show(entries.single);
    return;
  }
  _open(
    context,
    (close) => _Sheet(
      children: [
        Heading(fullDay(day)),
        for (final entry in entries)
          DateRow([entry], today: today, onTap: () => close(() => show(entry))),
      ],
    ),
  );
}

/// Opens all that is known about [entry], with ways to put it in the phone's
/// calendar and to the notice it comes from.
void _showDate(
  BuildContext context,
  DateEntry entry, {
  required DateTime today,
  required AddToCalendar addToCalendar,
}) {
  Future<void> add(CalendarEvent event) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await addToCalendar(event)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No calendar app found')),
      );
    }
  }

  _open(
    context,
    (close) => _Sheet(
      children: [
        _About(entry, today: today),
        for (final (name, event) in calendarEvents(entry))
          _Action(
            AppIcons.addToCalendar,
            name,
            onTap: () => close(() => unawaited(add(event))),
          ),
        if (_noticeOf(entry) case final item?) ...[
          _Action(
            AppIcons.newspaper,
            'Open the notice',
            onTap: () => close(
              () => unawaited(Navigator.of(context).push(ItemPage.route(item))),
            ),
          ),
          _Action(
            AppIcons.share,
            'Share',
            onTap: () => close(() => shareText(context, noticeShare(item))),
          ),
        ],
      ],
    ),
  );
}

FeedItem? _noticeOf(DateEntry entry) => switch (entry) {
  ExamEntry(:final exam) => exam.item,
  ClosingEntry(:final item) => item,
  HolidayEntry() || CutEntry() => null,
};

/// Opens a sheet; what is tapped in it closes it first.
void _open(
  BuildContext context,
  Widget Function(void Function(VoidCallback then) close) builder,
) => unawaited(
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => builder((then) {
      Navigator.of(sheet).pop();
      then();
    }),
  ),
);

class _Sheet extends StatelessWidget {
  const _Sheet({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Theme(
      // The dark sheet has the colour of the circles behind icons.
      data: theme.copyWith(
        colorScheme: colors.copyWith(
          surfaceContainerHigh: Color.alphaBlend(
            colors.primary.withValues(alpha: 0.12),
            theme.bottomSheetTheme.backgroundColor ?? colors.surface,
          ),
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.only(
            bottom: 12 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          children: children,
        ),
      ),
    );
  }
}

/// Its official name, in Tamil too for a holiday, its days, and the rest in a
/// few quiet lines.
class _About extends StatelessWidget {
  const _About(this.entry, {required this.today});

  final DateEntry entry;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final quiet = AppText.detail(context).copyWith(fontSize: 14);
    return Padding(
      padding: const EdgeInsets.fromLTRB(pageMargin, 0, pageMargin, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          Row(
            children: [
              RoundIcon(
                dateIcon(entry),
                size: 44,
                iconSize: 24,
                color: dateColor(context, entry),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      officialName(entry),
                      style: AppText.row(
                        context,
                      ).copyWith(fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                    if (nameBeside(entry) case final name?)
                      Text(name, style: quiet),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(datesInFull(entry), style: AppText.row(context)),
          for (final fact in dateFacts(entry, today: today))
            Text(fact, style: quiet),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.name, {required this.onTap});

  final IconData icon;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      minTileHeight: 52,
      minVerticalPadding: 4,
      contentPadding: const EdgeInsets.symmetric(horizontal: pageMargin),
      leading: Icon(
        icon,
        size: 22,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(name, style: AppText.row(context)),
      onTap: onTap,
    ),
  );
}
