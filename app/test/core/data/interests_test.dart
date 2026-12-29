import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/alerts/alert_switches.dart';
import 'package:lanka_radar/core/data/interests.dart';

void main() {
  final all = {...Interest.values};
  final on = {
    for (final alert in AlertSwitch.values)
      if (alert.on) alert,
  };

  test('each alert that starts on belongs to one interest', () {
    final alerts = [for (final interest in Interest.values) ...interest.alerts];

    expect(alerts.toSet(), on);
    expect(alerts, hasLength(on.length));
  });

  test('all of them follow the whole feed', () {
    expect(Interest.topicsOf(all), isNull);
    // What isn't in the feed takes nothing from it.
    expect(
      Interest.topicsOf(all.difference({Interest.power, Interest.holidays})),
      isNull,
    );
  });

  test('some of them follow their topics', () {
    expect(Interest.topicsOf({Interest.prices, Interest.power}), {
      'prices',
      'rates',
    });
    expect(Interest.topicsOf({Interest.power}), isEmpty);
  });

  test('a fresh install follows everything', () {
    expect(Interest.followed(topics: null, alerts: on), all);
  });

  test('the topics picked say what is followed, whatever its alert', () {
    expect(
      Interest.followed(topics: {'jobs', 'prices'}, alerts: const {}),
      // Prices come with the dollar.
      {Interest.jobs},
    );
  });

  test('power cuts and holidays go by their alerts', () {
    expect(
      Interest.followed(
        topics: null,
        alerts: {...on}..remove(AlertSwitch.power),
      ),
      all.difference({Interest.power}),
    );
  });
}
