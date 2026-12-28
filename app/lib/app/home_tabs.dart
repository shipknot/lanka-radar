import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// The home screen's tabs, in the bottom bar's order.
enum HomeTab {
  today('Today', AppIcons.house, AppIcons.houseFilled),
  prices('Prices', AppIcons.tag, AppIcons.tagFilled),
  notices('Notices', AppIcons.newspaper, AppIcons.newspaperFilled),
  dates('Dates', AppIcons.calendar, AppIcons.calendarFilled),
  power('Power', AppIcons.lightning, AppIcons.lightningFilled);

  const HomeTab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The tab a home-screen widget tap asks for, as in `lankaradar://prices`.
HomeTab? tabFromWidget(Uri? link) => link?.scheme == 'lankaradar'
    ? HomeTab.values.where((tab) => tab.name == link!.host).firstOrNull
    : null;

/// The tab on show, which a tapped notification can change too.
class TabSelection extends ValueNotifier<HomeTab> {
  TabSelection([super.value = HomeTab.today]);

  ({PricePage? page, String? line})? _prices;

  /// Shows Prices at [page] with [line] on its graph, or at its front. The tab
  /// chosen by its [value] alone stays as it was left.
  void openPrices({PricePage? page, String? line}) {
    _prices = (page: page, line: line);
    if (value == HomeTab.prices) {
      notifyListeners();
    } else {
      value = HomeTab.prices;
    }
  }

  /// What [openPrices] asked for, once.
  ({PricePage? page, String? line})? takePrices() {
    final asked = _prices;
    _prices = null;
    return asked;
  }
}
