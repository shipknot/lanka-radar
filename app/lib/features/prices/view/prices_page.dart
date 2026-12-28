import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/prices/cubit/prices_cubit.dart';
import 'package:lanka_radar/features/prices/price_book.dart';
import 'package:lanka_radar/features/prices/view/prices_view.dart';

/// A page of Prices on its own, for a price found by search: back returns to
/// the results.
class PricesPage extends StatelessWidget {
  const PricesPage({required this.page, super.key});

  /// [page], with the price [line] on its graph.
  static Route<void> route(HomeCubit home, PricePage page, {String? line}) =>
      MaterialPageRoute(
        builder: (context) => MultiBlocProvider(
          providers: [
            BlocProvider.value(value: home),
            BlocProvider(
              create: (context) =>
                  PricesCubit(PricesState(page: page, line: line)),
            ),
          ],
          child: PricesPage(page: page),
        ),
      );

  final PricePage page;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(page.title)),
    body: const PricesView(),
  );
}
