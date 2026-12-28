import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/shown.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/press.dart';
import 'package:lanka_radar/app/viz/sliver_turn.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/links.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/prices/cubit/prices_cubit.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/view/price_page_rows.dart';
import 'package:lanka_radar/features/prices/widgets/price_hero.dart';

/// Prices: six icons, one price in a large graph and the few asked for every
/// day; or, with an icon tapped, every price of that kind. The graph stays as
/// the pages under it change.
class PricesView extends StatefulWidget {
  const PricesView({this.open = openExternally, super.key});

  final OpenLink open;

  @override
  State<PricesView> createState() => _PricesViewState();
}

class _PricesViewState extends State<PricesView> with TickerProviderStateMixin {
  /// How far to the side a page starts.
  static const _aside = 26.0;

  /// Long enough for the rows' lines to draw one after another.
  static const _drawing = Duration(milliseconds: 1400);

  late final _turn = AnimationController(
    vsync: this,
    duration: Motion.turn,
    value: 1,
  );
  late final _lines = AnimationController(vsync: this, duration: _drawing);
  double _from = _aside;

  /// What the prices were worked out from, and the prices.
  Object? _source;
  late PriceBook _book;

  /// The last price on the graph, which waits there while a page without one
  /// is open.
  PriceLine? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lines.isDismissed) {
      _lines.run(context);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    _lines.dispose();
    super.dispose();
  }

  /// The parts of the home state shown here; anything else (a refresh
  /// starting, a topic picked in Notices) leaves the screen as it is.
  static bool _changed(HomeState before, HomeState now) =>
      before.nowCard != now.nowCard ||
      !identical(before.items, now.items) ||
      before.health != now.health ||
      before.gasDistrict != now.gasDistrict ||
      before.wholesaleCentre != now.wholesaleCentre ||
      before.foodMarket != now.foodMarket;

  PriceBook _bookFor(HomeState state) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final HomeState(
      :nowCard,
      :items,
      :gasDistrict,
      :wholesaleCentre,
      :foodMarket,
    ) = state;
    final source = (
      nowCard,
      items,
      gasDistrict,
      wholesaleCentre,
      foodMarket,
      today,
    );
    if (source != _source) {
      _source = source;
      _book = PriceBook(
        now: nowCard!,
        items: items ?? const <FeedItem>[],
        today: today,
        district: gasDistrict,
        centre: wholesaleCentre,
        market: foodMarket,
      );
    }
    return _book;
  }

  /// The page opened, or the front came back: its rows slide in from that
  /// side.
  void _turned(BuildContext context, PricesState state) {
    _from = state.page == null ? -_aside : _aside;
    final scroll = PrimaryScrollController.of(context);
    if (scroll.hasClients) {
      scroll.jumpTo(0);
    }
    _turn
      ..value = 0
      ..run(context);
    _lines
      ..value = 0
      ..run(context);
  }

  void _show(PriceLine price) {
    context.read<PricesCubit>().show(price);
    PrimaryScrollController.of(context).toTop(context);
  }

  @override
  Widget build(BuildContext context) => WhileShown<HomeCubit, HomeState>(
    buildWhen: _changed,
    builder: (context, home) {
      if (home.nowCard == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final book = _bookFor(home);
      return BlocConsumer<PricesCubit, PricesState>(
        listenWhen: (before, now) => before.page != now.page,
        listener: _turned,
        builder: (context, state) {
          final page = state.page;
          final prices = book.onGraph(page);
          final shown =
              prices.where((price) => price.id == state.line).firstOrNull ??
              prices.firstOrNull;
          _last = shown ?? _last;
          return RefreshIndicator(
            onRefresh: context.read<HomeCubit>().refresh,
            child: CustomScrollView(
              primary: true,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                if (page == null)
                  const SliverToBoxAdapter(
                    key: ValueKey('pages'),
                    child: _Pages(),
                  ),
                SliverToBoxAdapter(
                  key: const ValueKey('graph'),
                  child: Offstage(
                    offstage: shown == null,
                    child: switch (_last) {
                      null => null,
                      final price => PriceHero(
                        price: price,
                        range: state.range,
                        today: book.today,
                        onRange: context.read<PricesCubit>().showRange,
                      ),
                    },
                  ),
                ),
                SliverTurn(
                  key: const ValueKey('rows'),
                  turn: _turn,
                  from: _from,
                  sliver: PricePageRows(
                    page: page,
                    book: book,
                    shown: shown,
                    lines: _lines,
                    health: home.health,
                    onShow: _show,
                    open: widget.open,
                  ),
                ),
                const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
              ],
            ),
          );
        },
      );
    },
  );
}

/// The six kinds of prices, each opening its page.
class _Pages extends StatelessWidget {
  const _Pages();

  static const _pages = PricePage.values;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PricesCubit>();
    // In two rows with large text, so every name has room.
    final across = MediaQuery.textScalerOf(context).scale(10) > 12
        ? _pages.length ~/ 2
        : _pages.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
      child: Column(
        spacing: 10,
        children: [
          for (var first = 0; first < _pages.length; first += across)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final page in _pages.skip(first).take(across))
                  Expanded(
                    child: _PageButton(page, onTap: () => cubit.open(page)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton(this.page, {required this.onTap});

  final PricePage page;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    child: MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Column(
            children: [
              RoundIcon(page.icon, size: 46, iconSize: 24),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    page.title,
                    style: AppText.detail(
                      context,
                    ).copyWith(fontSize: 11.6, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
