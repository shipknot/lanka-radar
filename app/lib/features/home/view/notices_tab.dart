import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/shown.dart';
import 'package:lanka_radar/app/viz/choice_pills.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/notice_rows.dart';
import 'package:lanka_radar/features/home/widgets/each_minute.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/item/widgets/closing_ring.dart';
import 'package:lanka_radar/features/item/widgets/item_card.dart';
import 'package:lanka_radar/features/pdf/view/pdf_page.dart';
import 'package:lanka_radar/features/prices/widgets/place_picker.dart';

/// Notices: the job or exam closing first on a card, those closing after it,
/// then everything newest first, with each month's election and local council
/// notices in one row.
class NoticesTab extends StatefulWidget {
  const NoticesTab({super.key});

  @override
  State<NoticesTab> createState() => _NoticesTabState();
}

class _NoticesTabState extends State<NoticesTab>
    with SingleTickerProviderStateMixin {
  /// How many of those still open For you puts before the rest.
  static const _openForYou = 4;

  late final _arrival = AnimationController(
    vsync: this,
    duration: Motion.medium,
    value: 1,
  );

  /// What the rows were worked out from, and the rows.
  Object? _source;
  late List<NoticeRow> _rows;

  /// The months whose routine notices are open.
  final _open = <DateTime>{};

  @override
  void dispose() {
    _arrival.dispose();
    super.dispose();
  }

  /// The parts of the home state shown here.
  static bool _changed(HomeState before, HomeState now) =>
      !identical(before.items, now.items) ||
      before.notices != now.notices ||
      before.picked != now.picked ||
      before.newSince != now.newSince ||
      !listEquals(before.nowCard?.jobGazettes, now.nowCard?.jobGazettes) ||
      // Only the first sync's progress shows.
      (now.items?.isEmpty ?? true) &&
          (before.refreshing != now.refreshing || before.failed != now.failed);

  List<NoticeRow> _rowsFor(HomeState state, DateTime today) {
    final HomeState(:items, :notices, :picked, :nowCard) = state;
    final gazettes = switch (notices) {
      NoticeFilter.forYou when picked == null || picked.contains('jobs') =>
        nowCard?.jobGazettes,
      NoticeFilter.jobs => nowCard?.jobGazettes,
      _ => null,
    };
    final source = (items, notices, picked, gazettes, today);
    if (source != _source) {
      _source = source;
      _rows = noticeRows(
        state.visibleItems ?? const [],
        today: today,
        gazettes: gazettes ?? const [],
        openAtMost: notices == NoticeFilter.forYou ? _openForYou : null,
      );
    }
    if (_open.isEmpty) {
      return _rows;
    }
    return [
      for (final row in _rows) ...[
        row,
        if (row is RoutineRow && _open.contains(row.month))
          for (final item in row.items) ItemRow(item),
      ],
    ];
  }

  /// Another pill's list starts at its top.
  void _turned(BuildContext context, HomeState state) {
    final scroll = PrimaryScrollController.of(context);
    if (scroll.hasClients) {
      scroll.jumpTo(0);
    }
    _arrival
      ..value = 0
      ..run(context);
  }

  void _openItem(FeedItem item) =>
      unawaited(Navigator.of(context).push(ItemPage.route(item)));

  void _fold(DateTime month) => setState(() {
    if (!_open.remove(month)) {
      _open.add(month);
    }
  });

  @override
  Widget build(BuildContext context) => BlocListener<HomeCubit, HomeState>(
    listenWhen: (before, now) => before.notices != now.notices,
    listener: _turned,
    child: WhileShown<HomeCubit, HomeState>(
      buildWhen: _changed,
      builder: (context, state) => EachMinute(
        builder: (context, minute) => _list(context, state, dayOf(minute)),
      ),
    ),
  );

  Widget _list(BuildContext context, HomeState state, DateTime today) {
    final items = state.items;
    if (items == null || items.isEmpty && state.refreshing) {
      return const Center(child: CircularProgressIndicator());
    }
    final rows = _rowsFor(state, today);
    final cubit = context.read<HomeCubit>();
    return RefreshIndicator(
      onRefresh: cubit.refresh,
      child: CustomScrollView(
        primary: true,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // Gone while reading down the list, back on the way up.
          SliverFloatingHeader(
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ChoicePills(
                  labels: [
                    for (final filter in NoticeFilter.values) filter.label,
                  ],
                  selected: state.notices.index,
                  onSelected: (index) =>
                      cubit.showNotices(NoticeFilter.values[index]),
                ),
              ),
            ),
          ),
          SliverFadeTransition(
            opacity: _arrival,
            sliver: rows.isEmpty
                ? SliverToBoxAdapter(child: _Nothing(state: state))
                : SliverList.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, index) =>
                        _row(state, rows[index], today),
                  ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
        ],
      ),
    );
  }

  Widget _row(HomeState state, NoticeRow row, DateTime today) => switch (row) {
    ClosingRow(:final item) => MergeSemantics(
      child: Panel(
        onTap: () => _openItem(item),
        onLongPress: () => shareText(context, noticeShare(item)),
        child: ClosingWords(item, today: today),
      ),
    ),
    LatestRow() => const Heading('Latest'),
    MonthRow(:final month) => Heading(
      monthName(month, today: today),
      quiet: true,
    ),
    ItemRow(:final item) => ItemTile(
      item: item,
      isNew: state.isNew(item),
      onTap: () => _openItem(item),
    ),
    GazetteRow(:final gazette) => _GazetteTile(
      gazette: gazette,
      today: today,
      isNew: state.newSince?.isBefore(gazette.out) ?? false,
    ),
    RoutineRow(:final month, :final items) => _RoutineTile(
      count: items.length,
      newCount: items.where(state.isNew).length,
      open: _open.contains(month),
      onTap: () => _fold(month),
    ),
  };
}

/// A job gazette that is out before its English one. Its PDF opens in the app.
class _GazetteTile extends StatelessWidget {
  const _GazetteTile({
    required this.gazette,
    required this.today,
    required this.isNew,
  });

  final JobGazette gazette;
  final DateTime today;
  final bool isNew;

  static const _languages = {'Sinhala': 'pdf_si', 'Tamil': 'pdf_ta'};

  Future<void> _open(
    BuildContext context,
    String name,
    List<String> languages,
  ) async {
    final navigator = Navigator.of(context);
    final language = languages.length == 1
        ? languages.single
        : await pickPlace(context, places: languages, chosen: '', title: name);
    final link = gazette.links[_languages[language]];
    if (link != null) {
      await navigator.push(PdfPage.route(link, title: '$name ($language PDF)'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = '${longDate(gazette.week, today: today)} job gazette';
    final languages = [
      for (final MapEntry(:key, :value) in _languages.entries)
        if (gazette.links.containsKey(value)) key,
    ];
    return EntryRow(
      icon: AppIcons.jobs,
      title: '$name is out',
      detail: 'In ${languages.join(' and ')}, English comes later',
      // Its date is in the title.
      end: isNew
          ? EndText('New', color: Theme.of(context).colorScheme.primary)
          : null,
      onTap: () => unawaited(_open(context, name, languages)),
    );
  }
}

/// A month's election and local council notices, which a tap opens in place.
class _RoutineTile extends StatelessWidget {
  const _RoutineTile({
    required this.count,
    required this.newCount,
    required this.open,
    required this.onTap,
  });

  final int count;
  final int newCount;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = count == 1
        ? '1 routine official notice'
        : '$count routine official notices';
    const kind = 'Elections and local councils';
    return MergeSemantics(
      child: Semantics(
        expanded: open,
        child: EntryRow(
          icon: AppIcons.gavel,
          iconColor: colors.outline,
          title: title,
          span: TextSpan(
            text: title,
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
          detail: newCount == 0 ? kind : '$kind, $newCount new',
          mark: AnimatedRotation(
            turns: open ? 0.5 : 0,
            duration: Motion.of(context, Motion.short),
            child: Icon(
              AppIcons.down,
              size: 16,
              color: colors.onSurfaceVariant,
            ),
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// What the list says without a notice: what will come, or that nothing could.
class _Nothing extends StatelessWidget {
  const _Nothing({required this.state});

  final HomeState state;

  @override
  Widget build(BuildContext context) => Note(
    state.failed && (state.items?.isEmpty ?? true)
        ? "Couldn't get the notices. Pull down to try again."
        : state.notices.empty,
  );
}
