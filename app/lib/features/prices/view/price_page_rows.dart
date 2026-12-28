import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/harti_bulletin.dart';
import 'package:lanka_radar/core/data/health.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/market_report.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/phone_sources.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/core/format/source_notes.dart';
import 'package:lanka_radar/core/links.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/view/price_orders_page.dart';
import 'package:lanka_radar/features/prices/widgets/gas_bars.dart';
import 'package:lanka_radar/features/prices/widgets/mover_card.dart';
import 'package:lanka_radar/features/prices/widgets/place_picker.dart';
import 'package:lanka_radar/features/prices/widgets/price_row.dart';

/// A page of Prices under its graph, as a sliver: the front's few prices
/// without a [page], or all the prices of one kind.
class PricePageRows extends StatelessWidget {
  const PricePageRows({
    required this.page,
    required this.book,
    required this.shown,
    required this.lines,
    required this.health,
    required this.onShow,
    required this.open,
    super.key,
  });

  /// The Consumer Affairs Authority, for a shop that asks more than the law
  /// allows.
  static const hotline = '1977';

  /// How many days, and how many price changes, are listed.
  static const _days = 5;
  static const _changes = 12;

  final PricePage? page;
  final PriceBook book;

  /// The price on the graph.
  final PriceLine? shown;

  /// Runs from 0 to 1 as the page opens and its rows' lines draw.
  final Animation<double> lines;
  final Health? health;

  /// Puts a price on the graph.
  final ValueChanged<PriceLine> onShow;
  final OpenLink open;

  @override
  Widget build(BuildContext context) => SliverList.list(
    children: switch (page) {
      null => _front(),
      PricePage.fuel => _fuel(),
      PricePage.dollar => _dollar(),
      PricePage.gas => _gas(context),
      PricePage.food => _food(context),
      PricePage.wholesale => _wholesale(context),
      PricePage.legal => _legal(context),
    },
  );

  List<Widget> _front() => [
    if (book.movers.isNotEmpty) ...[
      Heading('Moving fastest', note: 'food in ${book.market}, in a week'),
      Movers(
        prices: book.movers,
        today: book.today,
        drawing: _drawing,
        onShow: onShow,
      ),
    ],
    if (book.everyDay.isNotEmpty) ...[
      const Heading('Every day'),
      for (final (index, price) in book.everyDay.indexed)
        _row(price, index, tall: true),
    ] else if (book.movers.isEmpty)
      const Note('No prices yet.'),
  ];

  List<Widget> _fuel() => [
    if (book.fuel.isEmpty)
      _nothing(NowRepository.ceypetcoSource, 'CEYPETCO')
    else ...[
      Heading(
        'All fuel',
        note: book.now.fuelFromGazette
            ? 'from the gazettes, a litre'
            : 'CEYPETCO, a litre',
      ),
      ?_note(NowRepository.ceypetcoSource, 'CEYPETCO'),
      for (final (index, price) in book.fuel.indexed)
        _row(price, index, tall: true),
    ],
    if (shown case final price? when price.points.length > 1) ...[
      Heading('Changes', note: price.name),
      for (final (point, change) in price.latest(_changes))
        PriceRow(
          name: longDate(point.day, today: book.today),
          value: amount(point.value),
          change: change,
        ),
    ],
    _source('CEYPETCO price list', Uri.parse(Ceypetco.page)),
  ];

  List<Widget> _dollar() => [
    if (book.dollar case final dollar?) ...[
      Heading(
        'Day by day',
        note: book.now.ratesFromBackup ? 'backup copy' : 'Central Bank',
      ),
      ?_note(NowRepository.cbslSource, 'The Central Bank'),
      for (final (point, change) in dollar.latest(_days))
        PriceRow(
          name: point.day == book.today ? 'Today' : dayName(point.day),
          value: amount(point.value),
          change: change,
        ),
    ] else
      _nothing(NowRepository.cbslSource, 'The Central Bank'),
    _source('Central Bank rates', Uri.parse(Cbsl.page)),
  ];

  List<Widget> _gas(BuildContext context) {
    final PriceBook(:litro, :laugfs, :today) = book;
    final list = litro?.list;
    final usual = [
      for (final prices in [litro, laugfs])
        prices?.prices
            .where((price) => price.size == PriceBook.cylinder)
            .firstOrNull
            ?.price,
    ];
    return [
      Heading.pick(
        PlacePill(
          place: book.district,
          onTap: () => unawaited(_pickDistrict(context)),
        ),
      ),
      if (usual case [final litro?, final laugfs?])
        GasBars(
          size: PriceBook.cylinder,
          litro: litro,
          laugfs: laugfs,
          drawing: _drawing(0),
        ),
      if (litro == null && laugfs == null) const Note('No prices yet.'),
      if (litro != null) ...[
        Heading(
          'Litro',
          note: litro.since == null
              ? null
              : 'list of ${longDate(litro.since!, today: today)}',
        ),
        ..._cylinders(litro, share: list == null ? null : noticeShare(list)),
      ],
      if (laugfs != null) ...[
        Heading(
          'Laugfs',
          note: laugfs.since == null
              ? null
              : 'since ${longDate(laugfs.since!, today: today)}',
        ),
        ..._cylinders(laugfs),
      ],
      if (list?.links['image'] case final image?)
        _source('Litro price list', Uri.parse(image)),
      _source('Laugfs price list', Uri.parse(laugfsPage)),
    ];
  }

  static List<Widget> _cylinders(GasPrices prices, {String? share}) => [
    for (final GasPrice(:size, :price, :before) in prices.prices)
      PriceRow(
        name: size,
        value: amount(price),
        change: before == null ? null : price - before,
        share: share,
      ),
  ];

  List<Widget> _food(BuildContext context) {
    final latest = book.now.market.latest;
    if (latest == null) {
      return [_nothing(NowRepository.marketSource, 'The Central Bank')];
    }
    return [
      Heading.pick(
        PlacePill(
          place: book.market,
          onTap: () => unawaited(_pickMarket(context)),
        ),
        note: 'a kilo, ${longDate(latest, today: book.today)}',
      ),
      ?_note(NowRepository.marketSource, 'The Central Bank'),
      ..._groups(book.food),
      _source('Central Bank report', MarketReport.of(latest)),
    ];
  }

  List<Widget> _wholesale(BuildContext context) {
    final latest = book.now.wholesale.latest;
    if (latest == null) {
      return [
        _nothing(NowRepository.wholesaleSource, 'HARTI'),
        _source('HARTI bulletins', HartiBulletin.listing),
      ];
    }
    return [
      Heading.pick(
        PlacePill(
          place: book.centre,
          onTap: () => unawaited(_pickCentre(context)),
        ),
        note: 'a kilo, ${longDate(latest, today: book.today)}',
      ),
      ?_note(NowRepository.wholesaleSource, 'HARTI'),
      ..._groups(book.wholesale),
      _source('HARTI bulletins', HartiBulletin.listing),
    ];
  }

  List<Widget> _legal(BuildContext context) => [
    Note(
      'The most a shop may charge, by law. Paying more? Call $hotline.',
      icon: AppIcons.phone,
      onTap: () => open(Uri(scheme: 'tel', path: hotline)),
    ),
    for (final group in book.legal) ...[
      Heading(group.title, note: group.note, quiet: true),
      for (final price in group.lines)
        PriceRow(
          name: price.name,
          detail: price.detail,
          value: amount(price.price),
          change: price.move?.change,
          share: price.share,
          onTap: () => Navigator.of(context).push(ItemPage.route(group.order!)),
        ),
    ],
    if (book.orders case [..., final first])
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OpenRow(
          icon: AppIcons.scroll,
          name: 'Price orders',
          detail:
              '${book.orders.length} gazettes since '
              '${monthName(first.published, today: book.today)}',
          onTap: () => Navigator.of(
            context,
          ).push(PriceOrdersPage.route(context.read<HomeCubit>())),
        ),
      ),
  ];

  List<Widget> _groups(List<PriceGroup> groups) {
    var index = 0;
    return [
      for (final group in groups) ...[
        Heading(group.title, note: group.note, quiet: true),
        for (final price in group.lines) _row(price, index++),
      ],
    ];
  }

  Widget _row(PriceLine price, int index, {bool tall = false}) => PriceRow.of(
    price,
    today: book.today,
    drawing: _drawing(index),
    tall: tall,
    onTap: price.drawn ? () => onShow(price) : null,
  );

  /// Lines draw one after another; those below the screen with the last.
  Animation<double> _drawing(int index) {
    final start = math.min(index, 8) * 0.06;
    return lines.drive(CurveTween(curve: Interval(start, start + 0.5)));
  }

  Widget? _note(String source, String who) =>
      switch (sourceNote(health, source, who: who, now: DateTime.now())) {
        null => null,
        final text => Note(text),
      };

  Widget _nothing(String source, String who) {
    final failed = health?.phone.any(
      (each) => each.source == source && each.lastError != null,
    );
    return Note(
      failed ?? false
          ? "No prices yet. $who's website hasn't answered."
          : 'No prices yet.',
    );
  }

  Widget _source(String text, Uri link) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: SourceLink(text, onTap: () => open(link)),
  );

  Future<void> _pickDistrict(BuildContext context) async {
    final home = context.read<HomeCubit>();
    final picked = await pickPlace(
      context,
      places: gasDistricts,
      chosen: book.district,
    );
    if (picked != null) {
      await home.setGasDistrict(picked);
    }
  }

  Future<void> _pickMarket(BuildContext context) async {
    final home = context.read<HomeCubit>();
    final picked = await pickPlace(
      context,
      places: foodMarkets,
      chosen: book.market,
      title: shown?.name,
      prices: shown == null ? const {} : book.atMarkets(shown!),
    );
    if (picked != null) {
      await home.setFoodMarket(picked);
    }
  }

  Future<void> _pickCentre(BuildContext context) async {
    final home = context.read<HomeCubit>();
    final picked = await pickPlace(
      context,
      places: wholesaleCentres,
      chosen: book.centre,
      title: shown?.name,
      prices: shown == null ? const {} : book.atCentres(shown!),
    );
    if (picked != null) {
      await home.setWholesaleCentre(picked);
    }
  }
}
