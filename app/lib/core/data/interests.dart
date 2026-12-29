import 'package:lanka_radar/core/alerts/alert_switches.dart';

/// What someone can follow: each brings its topics of the feed and its alerts.
/// Election notices, most of the gazettes, are only turned on in Alerts.
enum Interest {
  prices(
    'Prices',
    'Fuel, gas, food and the dollar',
    topics: {'prices', 'rates'},
    alerts: {AlertSwitch.prices, AlertSwitch.rates},
  ),
  power(
    'Power cuts',
    'Load shedding and breakdowns',
    alerts: {AlertSwitch.power},
  ),
  jobs(
    'Jobs',
    'Government vacancies',
    topics: {'jobs'},
    alerts: {AlertSwitch.jobs},
  ),
  exams(
    'Exams',
    'Timetables and applications',
    topics: {'exams'},
    alerts: {AlertSwitch.exams},
  ),
  holidays(
    'Holidays',
    'Poya days and long weekends',
    alerts: {AlertSwitch.holidays},
  ),
  official(
    'Official notices',
    'Taxes, wages and energy',
    topics: {'gazettes'},
    alerts: {AlertSwitch.taxes, AlertSwitch.energy, AlertSwitch.labour},
  );

  const Interest(
    this.title,
    this.words, {
    required this.alerts,
    this.topics = const {},
  });

  final String title;

  /// What it brings, in a few words.
  final String words;
  final Set<AlertSwitch> alerts;

  /// None for what isn't in the feed.
  final Set<String> topics;

  /// The interests followed with these [topics] picked (null for all) and
  /// [alerts] on. One without topics goes by its alerts.
  static Set<Interest> followed({
    required Set<String>? topics,
    required Set<AlertSwitch> alerts,
  }) => {
    for (final interest in values)
      if (interest.topics.isEmpty
          ? alerts.containsAll(interest.alerts)
          : topics?.containsAll(interest.topics) ?? true)
        interest,
  };

  /// The feed's topics that [interests] bring; null when that is all of them.
  static Set<String>? topicsOf(Set<Interest> interests) {
    final topics = {for (final interest in interests) ...interest.topics};
    return values.every((interest) => topics.containsAll(interest.topics))
        ? null
        : topics;
  }
}
