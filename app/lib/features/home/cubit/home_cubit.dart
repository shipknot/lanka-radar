import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/health.dart';
import 'package:lanka_radar/core/data/market_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/wholesale_prices.dart';
import 'package:lanka_radar/core/home_screen_widget.dart';
import 'package:lanka_radar/features/home/notice_rows.dart';

part 'home_state.dart';

class HomeCubit extends Cubit<HomeState> {
  HomeCubit(
    this._feed,
    this._phone,
    this._alerts,
    this._homeWidget, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const HomeState());

  /// Opening the app refreshes when the last refresh is older than this.
  static const staleAfter = Duration(minutes: 15);

  final FeedRepository _feed;
  final NowRepository _phone;
  final AlertsRepository _alerts;
  final HomeScreenWidget _homeWidget;
  final DateTime Function() _now;

  /// What the home-screen widget was last given, so it is sent again only
  /// when it changes.
  NowData? _onWidget;

  /// The power cuts the load shedding reminders were last set from.
  PowerNow? _reminded;

  /// Whether exact alarms were allowed when the reminders were last set; null
  /// before the first look.
  bool? _exactAlarms;
  StreamSubscription<List<FeedItem>>? _items;

  /// Whether the first open is asking what to follow; the notification
  /// permission waits for the answer.
  bool _asking = false;

  /// The numbers being read, and whether something changed since they began.
  Future<void>? _loading;
  bool _changed = false;

  /// Whether this is the first open of a fresh install: nothing was read, left
  /// or watched here yet. It asks what to follow, until [answered].
  Future<bool> firstOpen() async => _asking =
      await _feed.lastVisit() == null &&
      await _feed.lastRefresh() == null &&
      (await _phone.powerSetup()).places.isEmpty;

  /// What to follow was picked on the first open, or that was skipped.
  Future<void> answered() async {
    _asking = false;
    await _askPermission();
  }

  /// Takes what to follow and the district as they were just saved.
  Future<void> choicesSaved() async {
    final picked = await _feed.pickedTopics();
    final district = await _feed.gasDistrict();
    if (!isClosed) {
      emit(state.copyWith(picked: () => picked, gasDistrict: district));
    }
  }

  /// Shows the stored items as they change, marks what arrived since the last
  /// visit, and refreshes if the feed is stale.
  Future<void> watch() async {
    await _alerts.appShown(_now());
    final since = await _feed.lastVisit();
    final district = await _feed.gasDistrict();
    final centre = await _feed.wholesaleCentre();
    final market = await _feed.foodMarket();
    final picked = await _feed.pickedTopics();
    if (isClosed) {
      return;
    }
    emit(
      state.copyWith(
        newSince: () => since,
        gasDistrict: district,
        wholesaleCentre: centre,
        foodMarket: market,
        picked: () => picked,
      ),
    );
    _items = _feed.watchItems().listen((items) {
      emit(state.copyWith(items: items));
      unawaited(reloadNow());
    });
    await _refreshIfStale();
  }

  /// Pull to refresh: the feed and the sources the phone reads itself.
  Future<void> refresh() =>
      _refresh(_feed.refresh, () => _phone.refresh(onRead: _numbersCame));

  void showNotices(NoticeFilter filter) =>
      emit(state.copyWith(notices: filter));

  /// Shows wholesale vegetable prices at [centre].
  Future<void> setWholesaleCentre(String centre) async {
    await _feed.setWholesaleCentre(centre);
    if (!isClosed) {
      emit(state.copyWith(wholesaleCentre: centre));
    }
  }

  /// Shows food prices at [market].
  Future<void> setFoodMarket(String market) async {
    await _feed.setFoodMarket(market);
    if (!isClosed) {
      emit(state.copyWith(foodMarket: market));
    }
  }

  /// Shows LP gas prices for [district], here and in the gas alert.
  Future<void> setGasDistrict(String district) async {
    await _feed.setGasDistrict(district);
    if (!isClosed) {
      emit(state.copyWith(gasDistrict: district));
    }
  }

  /// Leaving the feed: what is on it now stops being new, and background syncs
  /// may alert again.
  Future<void> leave() async {
    await _feed.saveVisit(_now());
    await _alerts.appHidden();
  }

  /// Coming back: only what arrives from now on is new, and a stale feed
  /// refreshes.
  Future<void> resume() async {
    await _alerts.appShown(_now());
    // A background sync may have stored items this screen hasn't seen.
    _feed.notifyExternalChanges();
    final since = await _feed.lastVisit();
    if (isClosed) {
      return;
    }
    emit(state.copyWith(newSince: () => since));
    await _refreshIfStale();
  }

  Future<void> _refreshIfStale() => _refresh(
    () => _feed.refreshIfStale(staleAfter),
    () => _phone.refreshIfStale(staleAfter, onRead: _numbersCame),
  );

  Future<void> _refresh(
    Future<void> Function() feed,
    Future<void> Function() phone,
  ) async {
    emit(state.copyWith(refreshing: true, failed: false));
    // Side by side, so the numbers don't wait for the feed. The phone's
    // sources record their own failures, and the numbers say how old they are:
    // "failed" is about the feed. The items already shown stay either way.
    final numbers = _tried(phone);
    final failed = !await _tried(feed);
    await numbers;
    await _feed.updatePhoneItems();
    try {
      await _alerts.remindHolidays(
        await _phone.upcomingHolidays(),
        now: _now(),
      );
    } on Exception {
      // Scheduled again after the next refresh.
    }
    if (isClosed) {
      return;
    }
    emit(state.copyWith(refreshing: false, failed: failed));
    await reloadNow();
    await _askPermission();
  }

  /// Asks for the notification permission after the first sync that brings a
  /// feed, once.
  Future<void> _askPermission() async {
    if (!_asking &&
        !state.refreshing &&
        !state.failed &&
        (state.items?.isNotEmpty ?? false)) {
      await _alerts.askPermissionOnce();
    }
  }

  void _numbersCame() => unawaited(reloadNow());

  /// Whether [work] went through.
  static Future<bool> _tried(Future<void> Function() work) async {
    try {
      await work();
      return true;
    } on Exception {
      return false;
    }
  }

  /// Reads the numbers again from what the phone has stored. A refresh asks
  /// for this many times in a row: what comes while they are being read is
  /// read once, after it.
  Future<void> reloadNow() {
    _changed = true;
    return _loading ??= _loadWhileChanged();
  }

  Future<void> _loadWhileChanged() async {
    NowData card;
    try {
      do {
        _changed = false;
        try {
          card = await _phone.load(state.items ?? const []);
        } on Object {
          // Something is written in a way the app can't read. The feed, and
          // the numbers it had, still show.
          card = state.nowCard ?? const NowData();
        }
        final health = await _phone.health();
        if (isClosed) {
          return;
        }
        emit(state.copyWith(nowCard: card, health: health));
      } while (_changed);
    } finally {
      _loading = null;
    }
    await _afterShowing(card);
  }

  /// What follows from [card] being on screen: it doesn't alert later, and the
  /// reminders and the home-screen widget say the same.
  Future<void> _afterShowing(NowData card) async {
    await _alerts.powerShown(card.power);
    if (state.refreshing) {
      // The rest takes the thread that draws, so it waits for the refresh to
      // end instead of running again for each source.
      return;
    }
    // The reminders follow any change, such as a place added, or exact alarms
    // allowed in Android's settings (they come back here on resume).
    final exact = await _alerts.notifier.exactAlarmsAllowed();
    final alarmsChanged = _exactAlarms != null && exact != _exactAlarms;
    _exactAlarms = exact;
    if (card.power != _reminded || alarmsChanged) {
      _reminded = card.power;
      try {
        await _alerts.remindCuts(card.power, now: _now());
      } on Exception {
        // Scheduled again with the next change or sync.
      }
    }
    if (card != _onWidget) {
      _onWidget = card;
      await _homeWidget.show(card);
    }
  }

  @override
  Future<void> close() async {
    await _items?.cancel();
    return super.close();
  }
}
