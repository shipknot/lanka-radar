import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/search/search_results.dart';

part 'search_state.dart';

class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._feed, this._phone) : super(const SearchState());

  /// Shorter queries show the suggestions rather than half the feed.
  static const minLength = 2;

  final FeedRepository _feed;
  final NowRepository _phone;

  /// The prices and holidays to match, read once when search opens.
  NowData? _now;
  PriceLine? _gas;
  List<HolidayNow> _holidays = const [];
  String _centre = defaultWholesaleCentre;
  String _market = defaultFoodMarket;

  bool _searching = false;

  Future<void> load() async {
    final recent = await _feed.recentSearches();
    if (isClosed) {
      return;
    }
    emit(state.copyWith(recent: recent));
    final items = await _feed.watchItems().first;
    final now = await _phone.load(items);
    _now = now;
    _gas = PriceBook(
      now: now,
      items: items,
      today: DateTime.now(),
      district: await _feed.gasDistrict(),
    ).gas;
    _holidays = await _phone.upcomingHolidays();
    _centre = await _feed.wholesaleCentre();
    _market = await _feed.foodMarket();
    // A search typed before the prices were read has none.
    if (!isClosed && state.results != null) {
      await search(state.query);
    }
  }

  /// Searches as you type, one search at a time: what is typed while one runs
  /// is looked for next, and only the last of it.
  Future<void> search(String query) async {
    if (!_enough(query)) {
      emit(SearchState(query: query, recent: state.recent));
      return;
    }
    emit(state.copyWith(query: query));
    if (_searching) {
      return;
    }
    _searching = true;
    try {
      SearchResults? results;
      String searched;
      do {
        searched = state.query;
        results = _enough(searched) ? await _find(searched) : null;
      } while (!isClosed && state.query != searched);
      if (!isClosed) {
        emit(state.copyWith(results: () => results));
      }
    } finally {
      _searching = false;
    }
  }

  static bool _enough(String query) => query.trim().length >= minLength;

  Future<SearchResults> _find(String query) async {
    final notices = await _feed.search(query);
    return searchEverything(
      words: searchWords(query),
      notices: notices,
      inside: await _feed.searchInside(
        query,
        excluding: {for (final item in notices) item.id},
      ),
      now: _now,
      gas: _gas,
      holidays: _holidays,
      wholesaleCentre: _centre,
      foodMarket: _market,
    );
  }

  /// Shows only [group], or every group again.
  void showOnly(SearchGroup? group) => emit(state.copyWith(only: () => group));

  /// Remembers the query being looked at, for the recent searches.
  Future<void> remember() async {
    await _feed.rememberSearch(state.query);
    final recent = await _feed.recentSearches();
    if (!isClosed) {
      emit(state.copyWith(recent: recent));
    }
  }

  Future<void> forget(String query) async {
    await _feed.forgetSearch(query);
    final recent = await _feed.recentSearches();
    if (!isClosed) {
      emit(state.copyWith(recent: recent));
    }
  }
}
