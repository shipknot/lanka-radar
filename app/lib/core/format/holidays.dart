final _poya = RegExp(r'^(.+?) Full Moon Poya Day$');
final _dayAfter = RegExp(r'^(?:The )?Day (?:following|after) (.+)$');

/// Whether a holiday is a full moon day; the day after Vesak isn't.
bool isPoya(String name) => _poya.hasMatch(name) && !_dayAfter.hasMatch(name);

/// A holiday's name as people say it: "Duruthu Poya", "Christmas".
String shortHoliday(String name) {
  final poya = _poya.firstMatch(name);
  if (poya != null) {
    final month = poya[1]!;
    final after = _dayAfter.firstMatch(month);
    return after == null ? '$month Poya' : 'Day after ${after[1]}';
  }
  return _names[name] ?? name;
}

const _names = {
  'Tamil Thai Pongal Day': 'Thai Pongal',
  'Mahasivarathri Day': 'Maha Sivarathri',
  "Sinhala and Tamil New Year's Day": 'Sinhala and Tamil New Year',
  'Deepavali Festival Day': 'Deepavali',
  'Christmas Day': 'Christmas',
  'Eid al-Fitr': 'Ramazan Festival',
  'Eid al-Adha': 'Hajj Festival',
  'Milad-Un-Nabi': "Prophet's Birthday",
};
