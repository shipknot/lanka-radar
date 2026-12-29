import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/shown.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/dates_ahead.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/today_plan.dart';
import 'package:lanka_radar/features/home/widgets/each_minute.dart';
import 'package:lanka_radar/features/home/widgets/number_strip.dart';
import 'package:lanka_radar/features/home/widgets/today_lead.dart';
import 'package:lanka_radar/features/home/widgets/today_row.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/notices/view/week_page.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// Today: the numbers asked for every day in one slim row, the thing that
/// matters most on a card, then a handful of rows about what else is new or
/// coming.
class TodayTab extends StatefulWidget {
  const TodayTab({required this.tabs, this.now = DateTime.now, super.key});

  /// For what opens another tab.
  final TabSelection tabs;
  final DateTime Function() now;

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  /// What the plan was worked out from, and until when it holds.
  Object? _source;
  DateTime? _until;
  late Widget _page;

  /// The parts of the home state shown here; anything else (a refresh of a feed
  /// that shows already, a topic picked in Notices) leaves the screen as it is.
  static bool _changed(HomeState before, HomeState now) =>
      _waiting(before) != _waiting(now) ||
      before.failed != now.failed ||
      !identical(before.items, now.items) ||
      before.nowCard != now.nowCard ||
      before.newSince != now.newSince ||
      before.gasDistrict != now.gasDistrict ||
      !setEquals(before.picked, now.picked);

  /// Whether there is nothing to show yet. The numbers come a moment after the
  /// feed, and can change what leads.
  static bool _waiting(HomeState state) =>
      state.items == null ||
      state.nowCard == null ||
      (state.items!.isEmpty && state.refreshing);

  /// The page for [state], worked out again only when that or the day's course
  /// changes it.
  Widget _pageFor(HomeState state, DateTime clock) {
    final HomeState(:items, :nowCard, :newSince, :gasDistrict, :picked) = state;
    final source = (items, nowCard, newSince, gasDistrict, picked);
    if (source != _source || !clock.isBefore(_until!)) {
      final prices = PriceBook(
        now: nowCard!,
        items: items!,
        today: DateTime(clock.year, clock.month, clock.day),
        district: gasDistrict,
      );
      final plan = planToday(state, prices, clock: clock);
      _source = source;
      _until = plan.until;
      _page = _Today(
        plan: plan,
        prices: prices,
        tabs: widget.tabs,
        now: widget.now,
      );
    }
    return _page;
  }

  @override
  Widget build(BuildContext context) => WhileShown<HomeCubit, HomeState>(
    buildWhen: _changed,
    builder: (context, state) {
      if (_waiting(state)) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.items!.isEmpty) {
        return _Nothing(failed: state.failed);
      }
      return EachMinute(
        now: widget.now,
        builder: (context, clock) => _pageFor(state, clock),
      );
    },
  );
}

class _Today extends StatelessWidget {
  const _Today({
    required this.plan,
    required this.prices,
    required this.tabs,
    required this.now,
  });

  final TodayPlan plan;
  final PriceBook prices;
  final TabSelection tabs;
  final DateTime Function() now;

  void _open(BuildContext context, TodayEntry entry) {
    switch (entry) {
      case CutNow() || CutAhead():
        tabs.value = HomeTab.power;
      case PriceChange(:final page, :final line):
        tabs.openPrices(page: page, line: line.id);
      case DaysOff(:final day):
        tabs.openDates(day);
      case MoreClosing():
        tabs.openNotices();
      case NewInGazette(:final week):
        unawaited(Navigator.of(context).push(WeekPage.route(week)));
      case Closing(:final item) ||
          ExamAhead(exam: ExamDates(:final item)) ||
          NoticeEntry(:final item):
        unawaited(Navigator.of(context).push(ItemPage.route(item)));
    }
  }

  /// What a long press on [entry] shares, if anything.
  String? _share(TodayEntry entry) => switch (entry) {
    CutNow(:final cuts) => cutShare(cuts, checked: prices.now.power?.checked),
    PriceChange(:final line) => line.share,
    Closing(:final item) ||
    ExamAhead(exam: ExamDates(:final item)) ||
    NoticeEntry(:final item) => noticeShare(item),
    CutAhead() || DaysOff() || MoreClosing() || NewInGazette() => null,
  };

  @override
  Widget build(BuildContext context) {
    final TodayPlan(:lead, :coming, :notices, :fresh, :quiet) = plan;
    VoidCallback? share(TodayEntry entry) => switch (_share(entry)) {
      null => null,
      final text => () => shareText(context, text),
    };
    Widget row(TodayEntry entry) => TodayRow(
      entry,
      today: prices.today,
      now: now,
      onTap: () => _open(context, entry),
      onLongPress: share(entry),
    );
    return RefreshIndicator(
      onRefresh: context.read<HomeCubit>().refresh,
      child: ListView(
        primary: true,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          NumberStrip(prices: prices, tabs: tabs),
          if (lead == null)
            const Heading('Nothing new')
          else
            TodayLead(
              lead,
              today: prices.today,
              now: now,
              onTap: () => _open(context, lead),
              onLongPress: share(lead),
            ),
          ...coming.map(row),
          if (notices.isNotEmpty)
            fresh > 0
                ? Heading('New', note: '$fresh')
                : Heading('Latest', note: quiet ? 'Nothing new' : null),
          ...notices.map(row),
          _AllNotices(onTap: tabs.openNotices),
        ],
      ),
    );
  }
}

/// The quiet way to everything else.
class _AllNotices extends StatelessWidget {
  const _AllNotices({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: pageMargin),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'All notices',
                    style: AppText.row(
                      context,
                    ).copyWith(fontSize: 14.5, color: colors.primary),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(AppIcons.next, size: 14, color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Before the feed first loads, when it can't or is empty.
class _Nothing extends StatelessWidget {
  const _Nothing({required this.failed});

  final bool failed;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          failed ? "Couldn't load the feed" : 'Nothing yet',
          style: AppText.row(context),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => unawaited(context.read<HomeCubit>().refresh()),
          child: const Text('Try again'),
        ),
      ],
    ),
  );
}
