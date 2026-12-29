import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/features/dates/date_words.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';

TwoTone dateIcon(DateEntry entry) => switch (entry) {
  HolidayEntry(:final holiday) => holidayIcon(holiday.name),
  ExamEntry() => AppIcons.exams,
  ClosingEntry(:final item) => TopicLook.of(item).icon,
  CutEntry() => AppIcons.power,
};

/// Orange for what costs you: a chance that closes, or the power.
Color dateColor(BuildContext context, DateEntry entry) {
  final colors = Theme.of(context).colorScheme;
  return switch (entry) {
    HolidayEntry() || ExamEntry() => colors.primary,
    ClosingEntry() || CutEntry() => colors.tertiary,
  };
}

/// Something on the calendar as a row, or the applications that share one: what
/// it is, on which days, and how far off. Quiet once it is over.
class DateRow extends StatelessWidget {
  const DateRow(
    this.entries, {
    required this.today,
    required this.onTap,
    super.key,
  });

  /// The one thing it is about, or the applications; see [inRows].
  final List<DateEntry> entries;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final entry = entries.first;
    final title = rowTitle(entries);
    final countdown = dateCountdown(entry, today: today);
    final over = countdown == null;
    return EntryRow(
      icon: dateIcon(entry),
      iconColor: over ? colors.outline : dateColor(context, entry),
      title: title,
      span: over
          ? TextSpan(
              text: title,
              style: TextStyle(color: colors.onSurfaceVariant),
            )
          : null,
      detail: dateDetail(entry),
      end: over ? null : EndText(countdown),
      onTap: onTap,
    );
  }
}
