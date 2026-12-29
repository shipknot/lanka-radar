import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/holidays.dart';

void main() {
  test('holidays are named the way people say them', () {
    expect(shortHoliday('Duruthu Full Moon Poya Day'), 'Duruthu Poya');
    expect(
      shortHoliday('Day following Vesak Full Moon Poya Day'),
      'Day after Vesak',
    );
    expect(shortHoliday('Tamil Thai Pongal Day'), 'Thai Pongal');
    expect(
      shortHoliday("Sinhala and Tamil New Year's Day"),
      'Sinhala and Tamil New Year',
    );
    expect(shortHoliday('National Day'), 'National Day');
    expect(isPoya('Bak Full Moon Poya Day'), isTrue);
    expect(isPoya('Day after Vesak Full Moon Poya Day'), isFalse);
    expect(isPoya('May Day'), isFalse);
  });
}
