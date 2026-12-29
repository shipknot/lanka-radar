import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/core/alerts/alerts_repository.dart';
import 'package:lanka_radar/core/data/feed_repository.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/interests.dart';
import 'package:lanka_radar/core/data/now_repository.dart';

part 'welcome_state.dart';

/// What to follow and the district, kept once they are saved.
class WelcomeCubit extends Cubit<WelcomeState> {
  /// On a fresh install everything is on, so there is nothing to [load].
  WelcomeCubit(
    this._feed,
    this._phone,
    this._alerts, {
    required bool fresh,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(WelcomeState(loaded: fresh));

  final FeedRepository _feed;
  final NowRepository _phone;
  final AlertsRepository _alerts;
  final DateTime Function() _now;

  /// What was followed before anything was changed here.
  Set<Interest> _before = {...Interest.values};

  /// Reads what is followed now.
  Future<void> load() async {
    final topics = await _feed.pickedTopics();
    final alerts = await _alerts.switchesOn();
    final district = await _feed.gasDistrict();
    if (isClosed) {
      return;
    }
    _before = Interest.followed(topics: topics, alerts: alerts);
    emit(WelcomeState(loaded: true, following: _before, district: district));
  }

  void toggle(Interest interest) => emit(
    state.copyWith(
      following: state.following.contains(interest)
          ? ({...state.following}..remove(interest))
          : {...state.following, interest},
    ),
  );

  void setDistrict(String district) => emit(state.copyWith(district: district));

  /// Only what was turned on or off here changes its alerts: the rest stay as
  /// they were set in Alerts.
  Future<void> save() async {
    final WelcomeState(:following, :district) = state;
    await _feed.setPickedTopics(Interest.topicsOf(following));
    await _feed.setGasDistrict(district);
    final changed = _before
        .union(following)
        .difference(_before.intersection(following));
    for (final interest in changed) {
      for (final alert in interest.alerts) {
        await _alerts.setSwitch(alert, on: following.contains(interest));
      }
    }
    // Their reminders are set ahead of time.
    if (changed.contains(Interest.holidays)) {
      await _alerts.remindHolidays(
        await _phone.upcomingHolidays(),
        now: _now(),
        all: true,
      );
    }
    if (changed.contains(Interest.power)) {
      await _alerts.remindCuts(await _phone.powerNow(), now: _now());
    }
  }
}
