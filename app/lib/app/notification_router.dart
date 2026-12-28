import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:lanka_radar/app/home_tabs.dart';
import 'package:lanka_radar/core/alerts/notifier.dart';
import 'package:lanka_radar/core/alerts/weekly_alerts.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/features/item/view/item_page.dart';
import 'package:lanka_radar/features/notices/view/week_page.dart';

/// Opens what a tapped notification is about: the item, or a weekly gazette's
/// notices, over the home screen, or the Prices, Dates or Power tab for fuel
/// prices, holidays and power cuts. A tap on the home-screen widget opens its
/// tab the same way.
class NotificationRouter {
  NotificationRouter(this._feed, this.tabs);

  final FeedRepository _feed;
  final TabSelection tabs;
  final navigatorKey = GlobalKey<NavigatorState>();

  Future<void> open(String? payload) async {
    switch (payload) {
      case fuelPayload:
        showTab(HomeTab.prices);
      case holidaysPayload:
        showTab(HomeTab.dates);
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
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    tabs.value = tab;
  }
}
