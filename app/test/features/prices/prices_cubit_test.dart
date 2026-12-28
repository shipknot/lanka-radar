import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/features/prices/cubit/prices_cubit.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

import 'price_book_test.dart';

void main() {
  test('starts on the front, over a year', () {
    expect(PricesCubit().state, const PricesState());
    expect(PricesCubit().state.range, GraphRange.year);
  });

  test('a page keeps the price on the graph, the front starts again', () {
    final diesel = priceLine('fuel/Diesel');
    final cubit = PricesCubit()
      ..show(diesel)
      ..showRange(GraphRange.month)
      ..open(PricePage.fuel);

    expect(
      cubit.state,
      const PricesState(
        page: PricePage.fuel,
        line: 'fuel/Diesel',
        range: GraphRange.month,
      ),
    );

    cubit.back();
    expect(cubit.state, const PricesState(range: GraphRange.month));
  });

  test('only the ranges that show more than the one before', () {
    expect(GraphRange.worthwhile(14), [GraphRange.month]);
    expect(GraphRange.worthwhile(31), [GraphRange.month]);
    expect(GraphRange.worthwhile(40), [GraphRange.month, GraphRange.quarter]);
    expect(GraphRange.worthwhile(400), GraphRange.values);
  });

  test('a page can open with a price asked for', () {
    final cubit = PricesCubit()
      ..show(priceLine('dollar'))
      ..open(PricePage.food, line: 'food/Beans');

    expect(cubit.state.line, 'food/Beans');
  });
}
