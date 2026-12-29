import 'package:equatable/equatable.dart';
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

/// What a tab is asked to show.
sealed class TabRequest extends Equatable {
  const TabRequest();

  @override
  List<Object?> get props => const [];
}

final class PricesRequest extends TabRequest {
  const PricesRequest({this.page, this.line});

  final PricePage? page;
  final String? line;

  @override
  List<Object?> get props => [page, line];
}

final class NoticesRequest extends TabRequest {
  const NoticesRequest();
}

final class DatesRequest extends TabRequest {
  const DatesRequest(this.day);

  final DateTime day;

  @override
  List<Object?> get props => [day];
}

/// The tab on show, which a tapped notification can change too.
class TabSelection extends ValueNotifier<HomeTab> {
  TabSelection([super.value = HomeTab.today]);

  TabRequest? _asked;

  /// Shows Prices at [page] with [line] on its graph, or at its front. A tab
  /// chosen by its [value] alone stays as it was left.
  void openPrices({PricePage? page, String? line}) =>
      _ask(HomeTab.prices, PricesRequest(page: page, line: line));

  /// Shows all of Notices from its top.
  void openNotices() => _ask(HomeTab.notices, const NoticesRequest());

  /// Shows Dates at the month [day] is in.
  void openDates(DateTime day) => _ask(HomeTab.dates, DatesRequest(day));

  void _ask(HomeTab tab, TabRequest request) {
    _asked = request;
    if (value == tab) {
      notifyListeners();
    } else {
      value = tab;
    }
  }

  /// What the tab on show was asked for, once.
  TabRequest? take() {
    final asked = _asked;
    _asked = null;
    return asked;
  }
}
