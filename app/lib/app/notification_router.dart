import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/core/alerts/holiday_reminders.dart';
import 'package:lanka_radar/core/alerts/notifier.dart';
import 'package:lanka_radar/core/alerts/weekly_alerts.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/notices/view/week_page.dart';
import 'package:lanka_radar/features/prices/price_book.dart';

/// Opens what a tapped notification is about: the item, or a weekly gazette's
/// notices, over the home screen, or Prices at its fuel page, Dates or Power
/// for fuel prices, holidays and power cuts. A tap on the home-screen widget
/// opens its tab the same way.
class NotificationRouter {
  NotificationRouter(this._feed, this.tabs, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FeedRepository _feed;
  final TabSelection tabs;
  final DateTime Function() _now;
  final navigatorKey = GlobalKey<NavigatorState>();

  Future<void> open(String? payload) async {
    switch (payload) {
      case fuelPayload:
        _goHome();
        tabs.openPrices(page: PricePage.fuel);
      case holidaysPayload:
        _goHome();
        // The reminder comes the evening before.
        final now = _now();
        final evening = now.hour >= reminderHour;
        tabs.openDates(
          DateTime(now.year, now.month, now.day + (evening ? 1 : 0)),
        );
      case powerPayload:
        showTab(HomeTab.power);
      default:
        if (weekFrom(payload) case final week?) {
          _week(week);
        } else {
          await _item(itemIdFrom(payload));
        }
    }
  }

  Future<void> _item(String? id) async {
    final item = id == null ? null : await _feed.item(id);
    final navigator = navigatorKey.currentState;
    if (item != null && navigator != null) {
      unawaited(navigator.push(ItemPage.route(item)));
    }
  }

  void _week(DateTime week) {
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      unawaited(navigator.push(WeekPage.route(week)));
    }
  }

  void showTab(HomeTab tab) {
    _goHome();
    if (tab == HomeTab.prices) {
      tabs.openPrices();
    } else {
      tabs.value = tab;
    }
  }

  void _goHome() =>
      navigatorKey.currentState?.popUntil((route) => route.isFirst);
}
