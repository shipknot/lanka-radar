import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/empty_page.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/choice_pills.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/item/widgets/item_card.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/view/prices_page.dart';
import 'package:lanka_radar/features/search/cubit/search_cubit.dart';
import 'package:lanka_radar/features/search/search_results.dart';
import 'package:lanka_radar/features/search/widgets/hit_rows.dart';

/// One search over everything on the phone, as you type: prices, dates and
/// notices in groups, with recent searches and suggestions before you type.
class SearchPage extends StatelessWidget {
  const SearchPage({required this.tabs, super.key});

  static Route<void> route(TabSelection tabs, HomeCubit home) =>
      MaterialPageRoute(
        builder: (context) => BlocProvider.value(
          value: home,
          child: SearchPage(tabs: tabs),
        ),
      );

  /// Common searches, offered before typing.
  static const suggestions = [
    'Petrol 92',
    'Diesel',
    'US dollar',
    'Poya',
    'O/L',
    'A/L',
    'Tax',
    'Jobs',
  ];

  final TabSelection tabs;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SearchCubit(context.read(), context.read())..load(),
      child: _SearchView(tabs: tabs),
    );
  }
}

class _SearchView extends StatefulWidget {
  const _SearchView({required this.tabs});

  final TabSelection tabs;

  @override
  State<_SearchView> createState() => _SearchViewState();
}

class _SearchViewState extends State<_SearchView> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _searchFor(String query) {
    _field
      ..text = query
      ..selection = TextSelection.collapsed(offset: query.length);
    unawaited(context.read<SearchCubit>().search(query));
  }

  /// What was found opens over the results: back finds them without the
  /// keyboard, and the query is among the recent searches from now on.
  void _open(Route<void> route) {
    unawaited(context.read<SearchCubit>().remember());
    _focus.unfocus();
    unawaited(Navigator.of(context).push(route));
  }

  void _openItem(FeedItem item) => _open(ItemPage.route(item));

  /// Leaves search for Dates, at the month [day] is in.
  void _openDates(DateTime day) {
    unawaited(context.read<SearchCubit>().remember());
    Navigator.of(context).pop();
    widget.tabs.openDates(day);
  }

  /// Opens the page of Prices that has [hit], with it on the graph; a price
  /// order's price opens the order.
  void _openPrice(PriceHit hit) {
    void open(PricePage page, {String? line}) =>
        _open(PricesPage.route(context.read<HomeCubit>(), page, line: line));

    switch (hit) {
      case OrderPriceHit(:final order):
        _openItem(order);
      case FuelHit(:final fuel):
        open(PricePage.fuel, line: PriceBook.fuelId(fuel.name));
      case RateHit():
        open(PricePage.dollar);
      case GasHit():
        open(PricePage.gas);
      case MarketHit(:final quote):
        open(PricePage.food, line: PriceBook.foodId(quote.good.name));
      case WholesaleHit(:final quote):
        open(PricePage.wholesale, line: PriceBook.wholesaleId(quote.good));
    }
  }

  void _showOnly(SearchGroup? group) {
    context.read<SearchCubit>().showOnly(group);
    _toTop();
  }

  void _toTop() {
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SearchCubit>();
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: _Field(
            controller: _field,
            focus: _focus,
            onChanged: (query) => unawaited(cubit.search(query)),
            onSubmitted: () => unawaited(cubit.remember()),
            onClear: () {
              _searchFor('');
              _focus.requestFocus();
            },
          ),
        ),
      ),
      body: BlocConsumer<SearchCubit, SearchState>(
        listenWhen: (before, now) => before.results != now.results,
        listener: (context, state) => _toTop(),
        buildWhen: (before, now) =>
            before.results != now.results ||
            before.only != now.only ||
            before.recent != now.recent,
        builder: (context, state) => switch (state.results) {
          null => _Suggestions(
            recent: state.recent,
            onSearch: _searchFor,
            onForget: (query) => unawaited(cubit.forget(query)),
          ),
          final results when results.isEmpty => const EmptyPage(
            icon: AppIcons.nothingFound,
            title: 'No matches',
            hint: 'Try one short word, such as rice or poya.',
          ),
          final results => _Results(
            results: results,
            only: state.shown,
            controller: _scroll,
            onOnly: _showOnly,
            onPrice: _openPrice,
            onItem: _openItem,
            onDate: _openDates,
          ),
        },
      ),
    );
  }
}

/// Where the query is typed.
class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.focus,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = AppText.row(context).copyWith(fontWeight: FontWeight.w400);
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        focusNode: focus,
        autofocus: true,
        textInputAction: TextInputAction.search,
        style: text,
        decoration: InputDecoration(
          hintText: 'Prices, dates, notices',
          hintStyle: text.copyWith(color: colors.onSurfaceVariant),
          hintMaxLines: 1,
          filled: true,
          fillColor: colors.surfaceContainerLowest,
          contentPadding: EdgeInsets.zero,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
          prefixIcon: Icon(
            AppIcons.search,
            size: 20,
            color: colors.onSurfaceVariant,
            semanticLabel: 'Search',
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(AppIcons.close, size: 18),
                  onPressed: onClear,
                ),
        ),
        onChanged: onChanged,
        onSubmitted: (_) => onSubmitted(),
      ),
    );
  }
}

/// What was found, by group: the first few of each, or all of one.
class _Results extends StatelessWidget {
  const _Results({
    required this.results,
    required this.only,
    required this.controller,
    required this.onOnly,
    required this.onPrice,
    required this.onItem,
    required this.onDate,
  });

  /// How many of a group are listed while others follow it.
  static const _few = 5;

  final SearchResults results;
  final SearchGroup? only;
  final ScrollController controller;
  final ValueChanged<SearchGroup?> onOnly;
  final ValueChanged<PriceHit> onPrice;
  final ValueChanged<FeedItem> onItem;
  final ValueChanged<DateTime> onDate;

  @override
  Widget build(BuildContext context) {
    final groups = results.groups;
    final only = this.only;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (groups.length > 1)
          ChoicePills(
            labels: ['All', for (final group in groups) group.label],
            selected: only == null ? 0 : groups.indexOf(only) + 1,
            onSelected: (index) =>
                onOnly(index == 0 ? null : groups[index - 1]),
          ),
        Expanded(
          child: CustomScrollView(
            controller: controller,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              for (final group in groups)
                if (only == null || only == group)
                  ..._group(group, whole: only != null || groups.length == 1),
              const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _group(SearchGroup group, {required bool whole}) {
    final count = results.count(group);
    // Asking for all to see one more is not worth a tap.
    final listed = whole || count <= _few + 1 ? count : _few;
    return [
      SliverToBoxAdapter(child: Heading(group.label, note: '$count')),
      SliverList.builder(
        itemCount: listed,
        itemBuilder: (context, index) => _row(group, index),
      ),
      if (listed < count)
        SliverToBoxAdapter(
          child: _ShowAll(count: count, onTap: () => onOnly(group)),
        ),
      const SliverPadding(padding: EdgeInsets.only(bottom: 8)),
    ];
  }

  Widget _row(SearchGroup group, int index) {
    final words = results.words;
    switch (group) {
      case SearchGroup.prices:
        final hit = results.prices[index];
        return PriceHitRow(hit: hit, words: words, onTap: () => onPrice(hit));
      case SearchGroup.dates:
        final holiday = results.dates[index];
        return DateHitRow(
          holiday: holiday,
          words: words,
          onTap: () => onDate(holiday.day),
        );
      case SearchGroup.notices:
        final item = results.notices[index];
        return ItemTile(
          item: item,
          highlight: words,
          onTap: () => onItem(item),
        );
      case SearchGroup.inside:
        final hit = results.inside[index];
        return ItemTile(
          item: hit.item,
          highlight: words,
          line: hit.line,
          onTap: () => onItem(hit.item),
        );
    }
  }
}

class _ShowAll extends StatelessWidget {
  const _ShowAll({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        // Under the names of the rows above.
        padding: const EdgeInsetsDirectional.only(
          start: pageMargin + 38 + 13,
          end: pageMargin,
        ),
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          'Show all $count',
          style: AppText.row(context).copyWith(
            fontSize: 14.5,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    ),
  );
}

/// Before typing: the last searches, and common ones.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.recent,
    required this.onSearch,
    required this.onForget,
  });

  final List<String> recent;
  final ValueChanged<String> onSearch;
  final ValueChanged<String> onForget;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (recent.isNotEmpty) ...[
          const Heading('Recent'),
          for (final query in recent)
            _RecentRow(
              query: query,
              onTap: () => onSearch(query),
              onForget: () => onForget(query),
            ),
          const SizedBox(height: 8),
        ],
        const Heading('Suggestions'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: pageMargin),
          child: Wrap(
            spacing: 7,
            // The chips' touch areas keep the rows apart until large text
            // fills them.
            runSpacing: MediaQuery.textScalerOf(context).scale(8) - 8,
            children: [
              for (final suggestion in SearchPage.suggestions)
                ActionChip(
                  label: Text(suggestion),
                  labelStyle: AppText.row(context).copyWith(fontSize: 14.5),
                  side: BorderSide(color: colors.surfaceContainerLowest),
                  onPressed: () => onSearch(suggestion),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.query,
    required this.onTap,
    required this.onForget,
  });

  final String query;
  final VoidCallback onTap;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: pageMargin, end: 5),
        child: Row(
          children: [
            Icon(AppIcons.recent, size: 20, color: colors.onSurfaceVariant),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                query,
                style: AppText.row(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              tooltip: 'Forget',
              icon: Icon(
                AppIcons.close,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              onPressed: onForget,
            ),
          ],
        ),
      ),
    );
  }
}
