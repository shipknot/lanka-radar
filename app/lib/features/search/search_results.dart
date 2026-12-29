import 'package:equatable/equatable.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/harti_bulletin.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/core/data/search_text.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/labels.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// The groups search results come in, in the order they are shown.
enum SearchGroup {
  prices('Prices'),
  dates('Dates'),
  notices('Notices'),
  inside('In the text');

  const SearchGroup(this.label);

  final String label;
}

/// A price found by search.
sealed class PriceHit extends Equatable {
  const PriceHit();

  /// How it moved since the price before, or in a week for one that moves most
  /// days; null when neither is known.
  double? get change;

  static double? _change(double price, double? before) =>
      before == null ? null : ((price - before) * 100).roundToDouble() / 100;
}

/// A fuel's current price from CEYPETCO.
final class FuelHit extends PriceHit {
  const FuelHit(this.fuel);

  final FuelNow fuel;

  @override
  double? get change => PriceHit._change(fuel.price, fuel.was);

  @override
  List<Object?> get props => [fuel];
}

/// The latest USD/LKR rate.
final class RateHit extends PriceHit {
  const RateHit(this.rate, {this.weekAgo});

  final RateNow rate;
  final double? weekAgo;

  @override
  double? get change => PriceHit._change(rate.rate, weekAgo);

  @override
  List<Object?> get props => [rate, weekAgo];
}

/// Litro's latest price list.
final class GasHit extends PriceHit {
  const GasHit(this.list, {this.price});

  final FeedItem list;

  /// What the cylinder most homes use costs, when the list has it.
  final PriceLine? price;

  @override
  double? get change => price?.move?.change;

  @override
  List<Object?> get props => [list, price];
}

/// A price set in a price order, such as a can of tuna's.
final class OrderPriceHit extends PriceHit {
  const OrderPriceHit(this.order, this.number);

  final FeedItem order;
  final KeyNumber number;

  @override
  double? get change => PriceHit._change(number.value, number.previous);

  @override
  List<Object?> get props => [order, number];
}

/// A good's latest price in the Central Bank's daily price report.
final class MarketHit extends PriceHit {
  const MarketHit(this.quote, this.day);

  final MarketQuote quote;

  /// The report's day.
  final DateTime day;

  @override
  double? get change =>
      PriceHit._change(quote.price, weekBefore(quote.points)?.point.value);

  @override
  List<Object?> get props => [quote, day];
}

/// A good's latest wholesale range in HARTI's bulletin.
final class WholesaleHit extends PriceHit {
  const WholesaleHit(this.quote);

  final WholesaleQuote quote;

  @override
  double? get change => PriceHit._change(
    quote.now.middle,
    weekBefore(quote.middles)?.point.value,
  );

  @override
  List<Object?> get props => [quote];
}

/// Everything a search found, by group.
final class SearchResults extends Equatable {
  const SearchResults({
    this.words = const [],
    this.prices = const [],
    this.notices = const [],
    this.inside = const [],
    this.dates = const [],
  });

  /// What was looked for, to pick out in what was found.
  final List<String> words;
  final List<PriceHit> prices;

  /// Notices found by their title, issuer or number.
  final List<FeedItem> notices;

  /// Notices found only by their text.
  final List<TextHit> inside;
  final List<HolidayNow> dates;

  /// The groups something was found in.
  List<SearchGroup> get groups => [
    for (final group in SearchGroup.values)
      if (count(group) > 0) group,
  ];

  bool get isEmpty => groups.isEmpty;

  int count(SearchGroup group) => switch (group) {
    SearchGroup.prices => prices.length,
    SearchGroup.dates => dates.length,
    SearchGroup.notices => notices.length,
    SearchGroup.inside => inside.length,
  };

  @override
  List<Object?> get props => [words, prices, notices, inside, dates];
}

/// The words of a query, in lower case.
List<String> searchWords(String query) => [
  for (final word in query.toLowerCase().split(RegExp(r'\s+')))
    if (word.isNotEmpty) word,
];

/// Puts the results together: [notices] are the stored items the query found,
/// [inside] those found only by their text; the current prices and the
/// [holidays] ahead are matched here, each by its name and the usual ways of
/// asking for it. [gas] is the price a gas list is shown with.
SearchResults searchEverything({
  required List<String> words,
  required List<FeedItem> notices,
  required NowData? now,
  required List<HolidayNow> holidays,
  List<TextHit> inside = const [],
  PriceLine? gas,
  String wholesaleCentre = defaultWholesaleCentre,
  String foodMarket = defaultFoodMarket,
}) {
  bool matches(String text) {
    final lower = text.toLowerCase();
    return words.every((word) => _startsWord(lower, word));
  }

  final rate = now?.rates.firstOrNull;
  final gasList = now?.gas;
  final market = now?.market;
  return SearchResults(
    words: words,
    prices: [
      for (final fuel in now?.fuel ?? const <FuelNow>[])
        if (matches('${fuel.name} fuel ceypetco')) FuelHit(fuel),
      if (rate != null && matches('usd/lkr usd lkr dollar rupee exchange rate'))
        RateHit(rate, weekAgo: weekBefore(now!.rateHistory)?.point.value),
      if (gasList != null && matches('lp gas lpg litro gas cylinder'))
        GasHit(gasList, price: gas),
      if (market?.latest case final day?)
        for (final quote in market!.quotes(market: foodMarket))
          if (matches(quote.good.searchText)) MarketHit(quote, day),
      if (now?.wholesale case final wholesale?)
        for (final group in wholesaleGroups)
          for (final quote in wholesale.quotes(group, centre: wholesaleCentre))
            if (matches(quote.good.searchText)) WholesaleHit(quote),
      for (final order in notices)
        if (order.topic == 'prices')
          for (final number in order.keyNumbers)
            if (!fuelOrder.contains(shortLabel(number.label)) &&
                matches('${number.label} ${shortLabel(number.label)} price'))
              OrderPriceHit(order, number),
    ],
    notices: notices,
    inside: inside,
    dates: [
      for (final holiday in holidays)
        if (matches(
          '${holiday.name} ${holiday.tamil ?? ''} holiday '
          '${weekdayDate(holiday.day)}',
        ))
          holiday,
    ],
  );
}

/// Whether [word] starts a word of [text]: "rice" finds rice, not price.
bool _startsWord(String text, String word) => RegExp(
  r'(^|[^\p{L}\p{M}\p{N}])' + RegExp.escape(word),
  unicode: true,
).hasMatch(text);
