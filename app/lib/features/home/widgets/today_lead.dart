import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/sparkline.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/format/outages.dart';
import 'package:lanka_radar/features/home/today_plan.dart';
import 'package:lanka_radar/features/home/today_words.dart';
import 'package:lanka_radar/features/home/widgets/each_minute.dart';
import 'package:lanka_radar/features/item/widgets/closing_ring.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';
import 'package:lanka_radar/features/power/widgets/off_bar.dart';

/// The one thing that matters most now, on a card, in the form that fits it.
class TodayLead extends StatelessWidget {
  const TodayLead(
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
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Panel(
      onTap: onTap,
      onLongPress: onLongPress,
      child: switch (entry) {
        CutNow(:final cuts) => _Cut(cuts, now: now),
        final CutAhead ahead => _CutToCome(ahead, now: now),
        final PriceChange price => _Price(price, today: today),
        Closing(:final item) => ClosingWords(item, today: today),
        final DaysOff off => LeadWords(
          mark: _Mark(holidayIcon(off.holidays.first.name)),
          title: daysOffName(off),
          lines: [LeadLine(daysOffWhen(off))],
          end: DaysTo(
            off.day,
            today: today,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        ExamAhead(:final exam) => LeadWords(
          mark: const _Mark(AppIcons.exams),
          title: exam.name,
          lines: [LeadLine(examWhen(exam, today: today))],
          end: DaysTo(exam.first, today: today),
        ),
        final NewInGazette gazette => LeadWords(
          mark: const _Mark(AppIcons.jobs),
          title: newInGazette(gazette),
          lines: [LeadLine(gazetteOf(gazette.week, today: today))],
        ),
        NoticeEntry(:final item, :final isNew) => _Notice(
          item,
          isNew: isNew,
          today: today,
        ),
        MoreClosing(:final count) => LeadWords(
          mark: const _Mark(AppIcons.jobs),
          title: moreClosing(count),
        ),
      },
    ),
  );
}

class _Mark extends StatelessWidget {
  const _Mark(this.icon, {this.color});

  final TwoTone icon;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      RoundIcon(icon, size: 46, iconSize: 25, color: color);
}

class _Cut extends StatelessWidget {
  const _Cut(this.cuts, {required this.now});

  final PlaceCuts cuts;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LeadWords(
        mark: _Mark(
          AppIcons.powerOff,
          color: Theme.of(context).colorScheme.tertiary,
        ),
        title: 'No power at ${cuts.place.name}',
        size: 22,
        lines: [LeadLine(cutsWhy(cuts.outages))],
      ),
      const SizedBox(height: 14),
      EachMinute(
        now: now,
        builder: (context, now) => OffBar(cuts: cuts, now: now),
      ),
    ],
  );
}

class _CutToCome extends StatelessWidget {
  const _CutToCome(this.ahead, {required this.now});

  final CutAhead ahead;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final cut = ahead.cut;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LeadWords(
          mark: _Mark(
            AppIcons.power,
            color: Theme.of(context).colorScheme.tertiary,
          ),
          title: cutAheadTitle(ahead),
          lines: [
            EachMinute(
              now: now,
              builder: (context, now) => LeadLine(
                daysBetween(now, cut.start) == 0
                    ? startsIn(cut, now: now)
                    : cutDay(cut, now: now),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Large(cutHours(cut), size: 34),
      ],
    );
  }
}

class _Price extends StatelessWidget {
  const _Price(this.price, {required this.today});

  final PriceChange price;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final line = price.line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LeadWords(
          mark: _Mark(line.icon),
          title: priceTitle(price),
          lines: [
            // The dollar's title says since when.
            if (line.steps) LeadLine(priceSince(price, today: today)),
            if (price.others.isNotEmpty) LeadLine(alsoChanged(price)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Flexible(child: _Large(amount(line.price), unit: line.unit)),
            const SizedBox(width: 20),
            Expanded(
              child: Sparkline(
                points: since(
                  line.points,
                  DateTime(today.year - 1, today.month, today.day),
                ),
                steps: line.steps,
                until: today,
                color: moveColor(context, price.change),
                height: 40,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The number or the hours it is about.
class _Large extends StatelessWidget {
  const _Large(this.text, {this.unit = '', this.size = 44});

  final String text;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text.rich(
      TextSpan(
        text: text,
        style: AppText.hero(
          context,
        ).copyWith(fontSize: size, letterSpacing: -size / 35),
        children: [
          if (unit.isNotEmpty)
            TextSpan(
              text: ' $unit',
              style: AppText.detail(
                context,
              ).copyWith(fontSize: 14, letterSpacing: 0),
            ),
        ],
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.item, {required this.isNew, required this.today});

  final FeedItem item;
  final bool isNew;
  final DateTime today;

  @override
  Widget build(BuildContext context) => LeadWords(
    mark: _Mark(TopicLook.of(item).icon),
    title: cardTitle(item),
    lines: [
      if (cardDetail(item) case final who?) LeadLine(who),
      if (isNew)
        LeadLine('New', color: Theme.of(context).colorScheme.primary)
      else
        LeadLine(longDate(item.published, today: today)),
    ],
  );
}
