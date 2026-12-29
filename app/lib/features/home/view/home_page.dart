import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/shown.dart';
import 'package:lanka_radar/app/viz/radar.dart';
import 'package:lanka_radar/core/location.dart';
import 'package:lanka_radar/features/about/view/about_page.dart';
import 'package:lanka_radar/features/alerts/view/alerts_page.dart';
import 'package:lanka_radar/features/dates/cubit/dates_cubit.dart';
import 'package:lanka_radar/features/dates/view/dates_tab.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/notice_rows.dart';
import 'package:lanka_radar/features/home/view/notices_tab.dart';
import 'package:lanka_radar/features/home/view/today_tab.dart';
import 'package:lanka_radar/features/pdf/view/offline_pdfs_page.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';
import 'package:lanka_radar/features/power/view/power_tab.dart';
import 'package:lanka_radar/features/prices/cubit/prices_cubit.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/view/prices_view.dart';
import 'package:lanka_radar/features/search/view/search_page.dart';
import 'package:lanka_radar/features/sources/view/sources_page.dart';
import 'package:lanka_radar/features/welcome/view/welcome_page.dart';

/// The home screen: Today, Prices, Notices, Dates and Power in a bottom bar,
/// with search, the source warning and the menu on top.
class HomePage extends StatelessWidget {
  const HomePage({required this.tabs, this.locate = locatePhone, super.key});

  final TabSelection tabs;
  final Locate locate;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => HomeCubit(
            context.read(),
            context.read(),
            context.read(),
            context.read(),
          )..watch(),
        ),
        BlocProvider(create: (context) => PricesCubit()),
        BlocProvider(create: (context) => DatesCubit()),
        BlocProvider(create: (context) => PowerCubit(context.read())),
      ],
      child: _HomeView(tabs: tabs, locate: locate),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView({required this.tabs, required this.locate});

  final TabSelection tabs;
  final Locate locate;

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  /// The splash stays at most this long to know whether this is the first open.
  static const _firstOpenWait = Duration(milliseconds: 300);

  late final AppLifecycleListener _lifecycle;

  final _scrolls = {for (final tab in HomeTab.values) tab: ScrollController()};

  /// Made once, so changing tabs doesn't build them again.
  late final _pages = [
    for (final tab in HomeTab.values)
      PrimaryScrollController(
        controller: _scrolls[tab]!,
        child: switch (tab) {
          HomeTab.today => TodayTab(tabs: widget.tabs),
          HomeTab.prices => const PricesView(),
          HomeTab.notices => const NoticesTab(),
          HomeTab.dates => const DatesTab(),
          HomeTab.power => PowerTab(locate: widget.locate),
        },
      ),
  ];

  @override
  void initState() {
    super.initState();
    final cubit = context.read<HomeCubit>();
    _lifecycle = AppLifecycleListener(
      onHide: () => unawaited(cubit.leave()),
      onShow: () => unawaited(cubit.resume()),
    );
    widget.tabs.addListener(_tabShown);
    _tabShown();
    final binding = WidgetsBinding.instance..deferFirstFrame();
    unawaited(
      _welcome(cubit)
          .timeout(_firstOpenWait, onTimeout: () {})
          .whenComplete(binding.allowFirstFrame),
    );
  }

  @override
  void dispose() {
    widget.tabs.removeListener(_tabShown);
    _lifecycle.dispose();
    for (final scroll in _scrolls.values) {
      scroll.dispose();
    }
    super.dispose();
  }

  /// A fresh install first asks what to follow. The feed is read behind it.
  Future<void> _welcome(HomeCubit cubit) async {
    if (await cubit.firstOpen() && mounted) {
      final page = WelcomePage.firstRoute(context);
      unawaited(Navigator.of(context).push(page));
      unawaited(page.popped.then((_) => cubit.choicesSaved()));
      // Android's own question comes once Today is there.
      unawaited(page.completed.then((_) => cubit.answered()));
    }
  }

  /// The same page from the menu.
  Route<void> _topics() {
    final cubit = context.read<HomeCubit>();
    final page = WelcomePage.route();
    unawaited(page.popped.then((_) => cubit.choicesSaved()));
    return page;
  }

  /// A tab turns to what was asked for with it, and Power looks for cuts each
  /// time it is shown.
  void _tabShown() {
    switch (widget.tabs.take()) {
      case PricesRequest(:final page, :final line):
        final prices = context.read<PricesCubit>();
        page == null ? prices.back() : prices.open(page, line: line);
        _toStart(HomeTab.prices);
      case NoticesRequest():
        context.read<HomeCubit>().showNotices(NoticeFilter.forYou);
        _toStart(HomeTab.notices);
      case DatesRequest(:final day):
        context.read<DatesCubit>().open(day);
      case null:
    }
    if (widget.tabs.value == HomeTab.power) {
      unawaited(context.read<PowerCubit>().show());
    }
  }

  void _toStart(HomeTab tab) {
    final scroll = _scrolls[tab]!;
    if (scroll.hasClients) {
      scroll.jumpTo(0);
    }
  }

  /// Opens a tab; tapped again it goes to its top, Prices to its front and Dates
  /// to its year.
  void _open(HomeTab tab) {
    if (tab != widget.tabs.value) {
      widget.tabs.value = tab;
      return;
    }
    if (tab == HomeTab.prices) {
      context.read<PricesCubit>().back();
    } else if (tab == HomeTab.dates) {
      context.read<DatesCubit>().home();
    }
    _scrolls[tab]!.toTop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = widget.tabs;
    return ValueListenableBuilder<HomeTab>(
      valueListenable: tabs,
      builder: (context, tab, _) => Scaffold(
        appBar: _TopBar(
          tab: tab,
          actions: [
            BlocSelector<HomeCubit, HomeState, (bool, bool)>(
              selector: (state) => (
                state.refreshing,
                state.health?.needsALook(DateTime.now()) ?? false,
              ),
              builder: (context, status) => RadarStatus(
                refreshing: status.$1,
                quiet: status.$2,
                onTap: () => Navigator.of(context).push(SourcesPage.route()),
              ),
            ),
            IconButton(
              style: roundButton(context),
              tooltip: 'Search',
              icon: const Icon(AppIcons.search),
              onPressed: () => Navigator.of(
                context,
              ).push(SearchPage.route(tabs, context.read<HomeCubit>())),
            ),
            PopupMenuButton<Route<void> Function()>(
              style: roundButton(context),
              tooltip: 'More',
              icon: const Icon(AppIcons.more),
              onSelected: (route) => Navigator.of(context).push(route()),
              itemBuilder: (context) => [
                for (final (icon, name, route) in [
                  (AppIcons.sliders, 'Topics and district', _topics),
                  (AppIcons.bell, 'Alerts', AlertsPage.route),
                  (AppIcons.pdfFile, 'Offline PDFs', OfflinePdfsPage.route),
                  (AppIcons.broadcast, 'Sources', SourcesPage.route),
                  (AppIcons.info, 'About', AboutPage.route),
                ])
                  PopupMenuItem(
                    value: route,
                    child: _MenuName(icon: icon, name: name),
                  ),
              ],
            ),
          ],
        ),
        body: MultiBlocListener(
          listeners: [
            BlocListener<HomeCubit, HomeState>(
              listenWhen: (before, now) =>
                  !before.failed &&
                  now.failed &&
                  (now.items?.isNotEmpty ?? false),
              listener: (context, state) => ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text("Couldn't refresh"))),
            ),
            // Today's power cut cards follow what Power has read.
            BlocListener<PowerCubit, PowerState>(
              listenWhen: (before, now) =>
                  before.power != now.power || before.setup != now.setup,
              listener: (context, state) =>
                  unawaited(context.read<HomeCubit>().reloadNow()),
            ),
          ],
          child: Stack(
            children: [
              TabPages(index: tab.index, pages: _pages),
              _TopFade(_scrolls[tab]!),
              const _Fade(bar: Alignment.bottomCenter),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab.index,
          onDestinationSelected: (index) => _open(HomeTab.values[index]),
          destinations: [
            for (final tab in HomeTab.values)
              NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}

class _MenuName extends StatelessWidget {
  const _MenuName({required this.icon, required this.name});

  final IconData icon;
  final String name;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 14),
      Flexible(child: Text(name)),
    ],
  );
}

/// The tab's name over its page. On a page of Prices it is that page's, and an
/// arrow (or Android's back) leads to the front.
class _TopBar extends StatelessWidget implements PreferredSizeWidget {
  const _TopBar({required this.tab, required this.actions});

  final HomeTab tab;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) =>
      BlocSelector<PricesCubit, PricesState, PricePage?>(
        selector: (state) => tab == HomeTab.prices ? state.page : null,
        builder: (context, page) => PopScope(
          canPop: page == null,
          onPopInvokedWithResult: (popped, _) {
            // Told too when a month in Dates held the app open.
            if (!popped && page != null) {
              context.read<PricesCubit>().back();
            }
          },
          child: AppBar(
            leading: page == null
                ? null
                : BackButton(onPressed: context.read<PricesCubit>().back),
            titleSpacing: page == null ? pageMargin : 0,
            title: Text(page?.title ?? tab.label),
            actions: [...actions, const SizedBox(width: 8)],
          ),
        ),
      );
}

/// Lets the page fade out towards a bar instead of being cut off there.
class _Fade extends StatelessWidget {
  const _Fade({required this.bar});

  static const height = 14.0;

  /// Where the bar is.
  final Alignment bar;

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).colorScheme.surface;
    return Align(
      alignment: bar,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: -bar,
              end: bar,
              colors: [page.withValues(alpha: 0), page],
            ),
          ),
          child: const SizedBox(width: double.infinity, height: height),
        ),
      ),
    );
  }
}

/// The fade under the top bar, there once the page has scrolled.
class _TopFade extends StatelessWidget {
  const _TopFade(this.scroll);

  final ScrollController scroll;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: scroll,
    builder: (context, fade) => Opacity(
      opacity: scroll.hasClients
          ? (scroll.offset / _Fade.height).clamp(0.0, 1.0)
          : 0,
      child: fade,
    ),
    child: const _Fade(bar: Alignment.topCenter),
  );
}
