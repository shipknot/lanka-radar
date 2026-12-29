import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/sliver_turn.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';
import 'package:lanka_radar/features/dates/widgets/date_row.dart';
import 'package:lanka_radar/features/dates/widgets/dates_legend.dart';
import 'package:lanka_radar/features/dates/widgets/month_pager.dart';
import 'package:lanka_radar/features/dates/widgets/turn_in.dart';

/// A month by itself: its days large, and what they hold in rows. A sliver.
class MonthPage extends StatelessWidget {
  const MonthPage({
    required this.book,
    required this.month,
    required this.name,
    required this.days,
    required this.growing,
    required this.turn,
    required this.from,
    required this.onBack,
    required this.onTurned,
    required this.onDay,
    super.key,
  });

  final DatesBook book;
  final MonthDates month;

  /// Find its name and its days.
  final GlobalKey name;
  final GlobalKey days;

  /// Its name and days are still on their way, drawn by [Growth].
  final bool growing;

  /// The month arriving from one side; see [TurnIn].
  final Animation<double> turn;
  final double from;
  final VoidCallback onBack;
  final ValueChanged<DateTime> onTurned;

  /// What is on a day was tapped, there or in the rows under them.
  final void Function(DateTime day, List<DateEntry> entries) onDay;

  @override
  Widget build(BuildContext context) {
    final rows = month.rows;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              _header(context),
              const _WeekdayLetters(),
              Opacity(
                opacity: growing ? 0 : 1,
                child: MonthPager(
                  key: days,
                  book: book,
                  month: month.first,
                  onTurned: onTurned,
                  onDay: onDay,
                ),
              ),
            ],
          ),
        ),
        SliverTurn(
          turn: turn,
          from: from,
          sliver: SliverList.builder(
            itemCount: 1 + rows.length,
            itemBuilder: (context, index) => index == 0
                ? _legend(context)
                : DateRow(
                    rows[index - 1],
                    today: book.today,
                    onTap: () =>
                        onDay(rows[index - 1].first.first, rows[index - 1]),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _legend(BuildContext context) =>
      month.marks.isEmpty && month.longWeekends.isEmpty
      ? Padding(
          padding: const EdgeInsets.all(pageMargin),
          child: Text(
            'Nothing in ${monthHeading(month.first)}',
            style: AppText.detail(context),
          ),
        )
      : Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: DatesLegend(
            marks: month.marks,
            longWeekend: month.longWeekends.isNotEmpty,
          ),
        );

  Widget _header(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    VoidCallback? turnBy(int months) =>
        switch (book.monthBeside(month.first, months)) {
          final beside? => () => onTurned(beside),
          null => null,
        };
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                header: true,
                button: true,
                label: '${monthHeading(month.first)}, back to the year',
                onTap: onBack,
                excludeSemantics: true,
                child: InkWell(
                  onTap: onBack,
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimension,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        spacing: 8,
                        children: [
                          Icon(AppIcons.back, size: 20, color: colors.primary),
                          TurnIn(
                            turn: turn,
                            from: from,
                            child: Row(
                              spacing: 8,
                              children: [
                                Opacity(
                                  opacity: growing ? 0 : 1,
                                  child: Text(
                                    fullMonth(month.first),
                                    key: name,
                                    style: monthNameStyle(context),
                                  ),
                                ),
                                Text(
                                  '${month.first.year}',
                                  style: AppText.detail(context).copyWith(
                                    fontSize: 17,
                                    fontFeatures: tabular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            style: roundButton(context),
            tooltip: 'Previous month',
            icon: const Icon(AppIcons.previous),
            onPressed: turnBy(-1),
          ),
          IconButton(
            style: roundButton(context),
            tooltip: 'Next month',
            icon: const Icon(AppIcons.next),
            onPressed: turnBy(1),
          ),
        ],
      ),
    );
  }
}

TextStyle monthNameStyle(BuildContext context) => AppText.row(
  context,
).copyWith(fontSize: 28, fontWeight: FontWeight.w600, letterSpacing: -0.84);

/// Said with each day by a screen reader, so left out for it here.
class _WeekdayLetters extends StatelessWidget {
  const _WeekdayLetters();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: MonthPager.margin,
        vertical: 5,
      ),
      child: Row(
        children: [
          for (final letter in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
            Expanded(
              child: Text(
                letter,
                textAlign: TextAlign.center,
                style: AppText.detail(context),
              ),
            ),
        ],
      ),
    ),
  );
}
