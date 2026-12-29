import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/harti_bulletin.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/labels.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/format/share_texts.dart';

/// The pages of Prices, in the order of their icons.
enum PricePage {
  fuel('Fuel', AppIcons.fuel),
  dollar('Dollar', AppIcons.dollar),
  gas('Gas', AppIcons.gas),
  food('Food', AppIcons.carrot),
  wholesale('Wholesale', AppIcons.package),
  legal('Legal max', AppIcons.gavel);

  const PricePage(this.title, this.icon);

  final String title;
  final TwoTone icon;
}

/// How a price moved: by how much, and since when.
final class PriceMove extends Equatable {
  const PriceMove._(this.change, this.text, {this.percent});

  /// A price that holds until it is changed, against the one before.
  factory PriceMove.held(List<PricePoint> points, {required DateTime today}) {
    final steps = changes(points);
    final latest = steps.last;
    if (steps.length > 1) {
      final change = _rounded(latest.value - steps[steps.length - 2].value);
      return PriceMove._(
        change,
        '${amount(change.abs())} since ${cardDate(latest.day, today: today)}',
      );
    }
    return points.length > 1
        ? PriceMove._(0, 'Same since ${monthName(latest.day, today: today)}')
        : PriceMove._(null, 'since ${cardDate(latest.day, today: today)}');
  }

  /// A price that moves most days, against a week before. Null for the first
  /// one known.
  static PriceMove? weekly(List<PricePoint> points, {required DateTime today}) {
    final before = weekBefore(points);
    if (before == null) {
      return null;
    }
    final (:point, :week) = before;
    final change = _rounded(points.last.value - point.value);
    final since = 'since ${cardDate(point.day, today: today)}';
    final text = switch ((change == 0, week)) {
      (true, true) => 'Same as a week ago',
      (true, false) => 'Same $since',
      (false, _) => '${amount(change.abs())} ${week ? 'in a week' : since}',
    };
    return PriceMove._(
      change,
      text,
      percent: week && point.value > 0 ? change / point.value * 100 : null,
    );
  }

  /// Null when no earlier price is known.
  final double? change;

  /// Beside the large number: "30 since 30 Nov", "Same as a week ago".
  final String text;

  /// How much of the price a week before [change] is, when known.
  final double? percent;

  static double _rounded(double value) => (value * 100).roundToDouble() / 100;

  @override
  List<Object?> get props => [change, text, percent];
}

/// A price: a row or a card, and a line for the large graph.
final class PriceLine extends Equatable {
  const PriceLine({
    required this.id,
    required this.name,
    required this.unit,
    required this.icon,
    required this.points,
    this.steps = false,
    this.move,
    this.detail,
    this.range,
    this.share,
  });

  /// The same from one refresh to the next, whatever its name on a page.
  final String id;
  final String name;

  /// What the price is for: "a kilo, Pettah".
  final String unit;
  final TwoTone icon;

  /// Oldest first, never empty.
  final List<PricePoint> points;

  /// Each price holds until the next one.
  final bool steps;
  final PriceMove? move;

  /// What its row says besides the name: "since 30 Nov", "each".
  final String? detail;

  /// The day's lowest and highest price; the graph goes by the middle.
  final String? range;

  /// What a long press shares.
  final String? share;

  double get price => points.last.value;

  /// The day the price became what it is: a later list can repeat it.
  DateTime get since => changes(points).last.day;

  /// Whether there is a line to draw: a price of a single day has none.
  bool get drawn => steps || points.length > 1;

  /// How many days its graph can go back.
  int span(DateTime today) =>
      daysBetween(points.first.day, steps ? today : points.last.day);

  /// The last [count] prices, newest first, each with its change from the one
  /// before.
  List<(PricePoint, double?)> latest(int count) => [
    for (
      var index = points.length - 1;
      index >= math.max(0, points.length - count);
      index--
    )
      (
        points[index],
        index == 0
            ? null
            : PriceMove._rounded(points[index].value - points[index - 1].value),
      ),
  ];

  @override
  List<Object?> get props => [
    id,
    name,
    unit,
    icon,
    points,
    steps,
    move,
    detail,
    range,
    share,
  ];
}

/// Prices under one name.
final class PriceGroup extends Equatable {
  const PriceGroup(this.title, this.lines, {this.note, this.order});

  final String title;
  final String? note;
  final List<PriceLine> lines;

  /// The gazette that set them.
  final FeedItem? order;

  @override
  List<Object?> get props => [title, note, lines, order];
}

/// Everything Prices shows, worked out from what the phone has stored; each
/// part when a page first asks for it.
class PriceBook {
  PriceBook({
    required this.now,
    required this.items,
    required this.today,
    this.district = defaultGasDistrict,
    this.centre = defaultWholesaleCentre,
    this.market = defaultFoodMarket,
  });

  /// The cylinder most homes use, and the fuels most cars do.
  static const cylinder = '12.5 kg';
  static const _usual = ['Petrol 92', 'Diesel'];

  /// How many foods [movers] has.
  static const _fastest = 5;

  static String fuelId(String name) => 'fuel/$name';
  static String foodId(String name) => 'food/$name';
  static String wholesaleId(WholesaleGood good) =>
      'wholesale/${good.group}/${good.name}';

  static TwoTone fuelIcon(String name) =>
      name.toLowerCase().contains('kerosene')
      ? AppIcons.kerosene
      : AppIcons.fuel;

  final NowData now;
  final List<FeedItem> items;
  final DateTime today;

  /// Where gas, vegetables wholesale and food are priced.
  final String district;
  final String centre;
  final String market;

  late final List<PriceLine> fuel = [
    for (final price in now.fuel)
      if (now.fuelHistories[price.name] case final points?
          when points.isNotEmpty)
        PriceLine(
          id: fuelId(price.name),
          name: price.name,
          unit: 'a litre',
          icon: fuelIcon(price.name),
          points: points,
          steps: true,
          move: PriceMove.held(points, today: today),
          detail: 'since ${cardDate(price.since, today: today)}',
          share: fuelShare(
            price,
            asOf: now.fuelAsOf ?? today,
            fromGazette: now.fuelFromGazette,
          ),
        ),
  ];

  late final PriceLine? dollar = now.rateHistory.isEmpty
      ? null
      : PriceLine(
          id: 'dollar',
          name: 'US dollar',
          unit: 'in rupees',
          icon: AppIcons.dollar,
          points: now.rateHistory,
          move: PriceMove.weekly(now.rateHistory, today: today),
          detail: now.rateHistory.last.day == today
              ? 'today'
              : cardDate(now.rateHistory.last.day, today: today),
          share: now.rates.isEmpty
              ? null
              : rateShare(now.rates, backup: now.ratesFromBackup),
        );

  late final GasPrices? litro = gasPrices(items, district);
  late final GasPrices? laugfs = now.laugfs?.at(district);

  /// Litro's usual cylinder over its price lists.
  late final PriceLine? gas = switch (gasHistory(items, district, cylinder)) {
    [] => null,
    final points => PriceLine(
      id: 'gas',
      name: 'Litro gas',
      unit: '$cylinder, $district',
      icon: AppIcons.gas,
      points: points,
      steps: true,
      move: PriceMove.held(points, today: today),
      detail: '$cylinder, $district',
      share: litro?.list == null ? null : noticeShare(litro!.list!),
    ),
  };

  /// The front's few rows.
  late final List<PriceLine> everyDay = [
    ...fuel.where((line) => _usual.contains(line.name)),
    ?dollar,
    ?gas,
  ];

  late final List<PriceGroup> food = [
    for (final MapEntry(key: section, value: title) in _foodSections.entries)
      if (_quotes.where((quote) => quote.good.section == section).toList()
          case final quotes when quotes.isNotEmpty)
        _foodGroup(title, quotes),
  ];

  /// The foods that moved most in a week, for their price.
  late final List<PriceLine> movers =
      (food
              .expand((group) => group.lines)
              .where((line) => (line.move?.percent ?? 0) != 0)
              .toList()
            ..sort(
              (a, b) =>
                  b.move!.percent!.abs().compareTo(a.move!.percent!.abs()),
            ))
          .take(_fastest)
          .toList();

  /// Vegetables at the centre picked; rice and dried foods at Pettah.
  late final List<PriceGroup> wholesale = [
    for (final group in wholesaleGroups)
      if (now.wholesale.quotes(group, centre: centre) case final quotes
          when quotes.isNotEmpty)
        PriceGroup(
          group == 'Other' ? 'Other foods' : group,
          [for (final quote in quotes) _wholesaleLine(quote)],
          note: group == 'Vegetables' ? null : 'at $foodsMarket',
        ),
  ];

  /// The prices in force that price orders set, by order, newest first.
  late final List<PriceGroup> legal = () {
    final histories = goodsHistory(items);
    final byOrder = <FeedItem, List<PriceLine>>{};
    for (final MapEntry(key: label, value: order) in goodsOrders(
      items,
    ).entries) {
      final points = histories[label]!;
      final (:name, :upTo) = orderedGood(label);
      final changed = changes(points).length > 1;
      (byOrder[order] ??= []).add(
        PriceLine(
          id: 'legal/$label',
          name: name,
          unit: '',
          icon: AppIcons.gavel,
          points: points,
          steps: true,
          move: changed ? PriceMove.held(points, today: today) : null,
          detail: upTo,
          share: goodShare(label, points, order),
        ),
      );
    }
    final orders = byOrder.keys.toList()
      ..sort((a, b) => b.published.compareTo(a.published));
    return [
      for (final order in orders)
        PriceGroup(
          switch (order.data['goods']) {
            final String goods => goods,
            _ => 'Price order',
          },
          byOrder[order]!,
          note: 'gazette of ${longDate(order.published, today: today)}',
          order: order,
        ),
    ];
  }();

  /// Every price gazette, newest first.
  late final List<FeedItem> orders = priceOrders(items);

  /// What the food [line] costs at each market, as far as the latest report
  /// says.
  Map<String, String> atMarkets(PriceLine line) => {
    for (final good in now.market.goods)
      if (foodId(good.name) == line.id)
        for (final place in foodMarkets)
          if (good.prices[place]?.lastOrNull case final point?
              when point.day == now.market.latest)
            place: amount(point.value),
  };

  /// What the vegetable [line] costs wholesale at each centre in the latest
  /// bulletin.
  Map<String, String> atCentres(PriceLine line) => {
    for (final good in now.wholesale.goods)
      if (wholesaleId(good) == line.id)
        for (final place in wholesaleCentres)
          if (good.quoteAt(place, now.wholesale.latest!) case final quote?)
            place: rangeText(quote.now.low, quote.now.high),
  };

  /// The prices [page] can show in the large graph; the front (null) has its
  /// own few.
  List<PriceLine> onGraph(PricePage? page) => [
    for (final line in switch (page) {
      null => [...everyDay, ...movers],
      PricePage.fuel => fuel,
      PricePage.dollar => [?dollar],
      PricePage.food => food.expand((group) => group.lines),
      PricePage.wholesale => wholesale.expand((group) => group.lines),
      PricePage.gas || PricePage.legal => const <PriceLine>[],
    })
      if (line.drawn) line,
  ];

  late final List<MarketQuote> _quotes = now.market.quotes(market: market);

  /// The report's sections, in the order and under the names shown.
  static const _foodSections = {
    'Vegetables': 'Vegetables',
    'Other': 'Every day',
    'Rice': 'Rice',
    'Fruits': 'Fruit',
    'Fish': 'Fish',
  };

  PriceGroup _foodGroup(String title, List<MarketQuote> quotes) {
    // Fish has one market of its own: said once, for all of it.
    final places = {for (final quote in quotes) quote.market};
    final elsewhere = places.length == 1 && places.single != market
        ? places.single
        : null;
    return PriceGroup(title, [
      for (final quote in quotes)
        _foodLine(quote, sayPlace: elsewhere == null && quote.market != market),
    ], note: elsewhere == null ? null : 'at $elsewhere');
  }

  PriceLine _foodLine(MarketQuote quote, {required bool sayPlace}) {
    final good = quote.good;
    final unit = good.aUnit;
    final extras = [if (unit != 'a kilo') unit, if (sayPlace) quote.market];
    return PriceLine(
      id: foodId(good.name),
      name: foodName(good.name),
      unit: '$unit, ${quote.market}',
      icon: foodIcon(good.name, good.section),
      points: quote.points,
      move: PriceMove.weekly(quote.points, today: today),
      detail: extras.isEmpty ? null : extras.join(', '),
      share: marketShare(quote, day: quote.points.last.day),
    );
  }

  PriceLine _wholesaleLine(WholesaleQuote quote) {
    final good = quote.good;
    final RangePoint(:low, :high) = quote.now;
    final points = quote.middles;
    return PriceLine(
      id: wholesaleId(good),
      name: good.name,
      unit: low == high
          ? '${good.aUnit}, ${quote.market}'
          : '${amount(low)} to ${amount(high)} ${good.aUnit}',
      icon: foodIcon(good.name, good.group),
      points: points,
      move: PriceMove.weekly(points, today: today),
      detail: good.aUnit == 'a kilo' ? null : good.aUnit,
      range: rangeText(low, high),
    );
  }

  static const _icons = {
    'carrot': AppIcons.carrot,
    'chilli': AppIcons.pepper,
    'coconut': AppIcons.palm,
    'egg': AppIcons.egg,
    'dhal': AppIcons.grains,
    'gram': AppIcons.grains,
    'onion': AppIcons.plant,
    'potato': AppIcons.plant,
    'sprat': AppIcons.fish,
    'katta': AppIcons.fish,
  };

  /// A food's icon, by its name or else by the [section] it is listed in.
  static TwoTone foodIcon(String name, String section) {
    final lower = name.toLowerCase();
    for (final MapEntry(key: word, value: icon) in _icons.entries) {
      if (lower.contains(word)) {
        return icon;
      }
    }
    return switch (section) {
      'Vegetables' => AppIcons.plant,
      'Fruits' => AppIcons.fruit,
      'Rice' => AppIcons.grains,
      'Fish' => AppIcons.fish,
      _ => AppIcons.basket,
    };
  }
}
