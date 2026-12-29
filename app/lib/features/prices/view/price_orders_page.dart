import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/core/data/price_history.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/item/widgets/item_card.dart';

/// Every gazette about prices, newest first.
class PriceOrdersPage extends StatelessWidget {
  const PriceOrdersPage({super.key});

  static Route<void> route(HomeCubit home) => MaterialPageRoute(
    builder: (context) =>
        BlocProvider.value(value: home, child: const PriceOrdersPage()),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Price orders')),
    body: BlocBuilder<HomeCubit, HomeState>(
      buildWhen: (before, now) =>
          !identical(before.items, now.items) ||
          before.newSince != now.newSince,
      builder: (context, state) {
        final orders = priceOrders(state.items ?? const []);
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 28),
          itemCount: orders.length,
          itemBuilder: (context, index) {
            final order = orders[index];
            return ItemTile(
              item: order,
              isNew: state.isNew(order),
              onTap: () => Navigator.of(context).push(ItemPage.route(order)),
            );
          },
        );
      },
    ),
  );
}
