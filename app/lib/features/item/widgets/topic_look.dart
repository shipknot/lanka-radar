import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/now_data.dart';
import 'package:lanka_radar/core/format/holidays.dart';
import 'package:lanka_radar/core/format/labels.dart';

/// A moon for a poya day, a sun for any other holiday.
TwoTone holidayIcon(String name) => isPoya(name) ? AppIcons.moon : AppIcons.sun;

/// How an item's kind looks: the icon at the start of its row, and the name its
/// page has beside it.
enum TopicLook {
  fuel(AppIcons.fuel, 'Fuel prices'),
  prices(AppIcons.priceTag, 'Price order'),
  gas(AppIcons.gas, 'Gas prices'),
  market(AppIcons.basket, 'Food prices'),
  rates(AppIcons.dollar, 'Exchange rate'),
  exams(AppIcons.exams, 'Exams and courses'),
  jobs(AppIcons.jobs, 'Job vacancy'),
  holiday(AppIcons.sun, 'Holiday'),
  taxes(AppIcons.receipt, 'Taxes and imports'),
  energy(AppIcons.power, 'Energy'),
  labour(AppIcons.scales, 'Wages and labour'),
  elections(AppIcons.bank, 'Elections and local councils'),
  notice(AppIcons.scroll, 'Official notice');

  const TopicLook(this.icon, this.label);

  final TwoTone icon;
  final String label;

  static TopicLook of(FeedItem item) {
    if (isGasList(item)) {
      return gas;
    }
    return switch (item.topic) {
      'prices'
          when item.keyNumbers.any(
            (number) => fuelOrder.contains(shortLabel(number.label)),
          ) =>
        fuel,
      'prices' => prices,
      'rates' => rates,
      'exams' => exams,
      'jobs' => jobs,
      _ => switch (item.data['group']) {
        'prices-taxes' => taxes,
        'energy' => energy,
        'labour' => labour,
        'elections' => elections,
        _ => notice,
      },
    };
  }
}
