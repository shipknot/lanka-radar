import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// How far back the large graph looks.
enum GraphRange {
  month('1M', 31),
  quarter('3M', 92),
  half('6M', 183),
  year('1Y', 366);

  const GraphRange(this.label, this.days);

  final String label;
  final int days;

  /// The ranges worth a tap for prices that go back [span] days: a longer one
  /// than the first to show them all would draw the same graph again.
  static List<GraphRange> worthwhile(int span) => [
    for (final range in values)
      if (range.index == 0 || values[range.index - 1].days < span) range,
  ];
}

final class PricesState extends Equatable {
  const PricesState({this.page, this.line, this.range = GraphRange.year});

  /// The page open; null on the front.
  final PricePage? page;

  /// The [PriceLine.id] on the graph; the page's first price without one, or
  /// when the page doesn't have it.
  final String? line;
  final GraphRange range;

  @override
  List<Object?> get props => [page, line, range];
}

/// Where Prices is: its page, and what the large graph shows.
class PricesCubit extends Cubit<PricesState> {
  PricesCubit([super.initialState = const PricesState()]);

  /// Opens [page] with [line] on its graph; without one, the price there now
  /// stays if the page has it.
  void open(PricePage page, {String? line}) => emit(
    PricesState(page: page, line: line ?? state.line, range: state.range),
  );

  /// Back to the front, and its own first price.
  void back() => emit(PricesState(range: state.range));

  void show(PriceLine line) =>
      emit(PricesState(page: state.page, line: line.id, range: state.range));

  void showRange(GraphRange range) =>
      emit(PricesState(page: state.page, line: state.line, range: range));
}
