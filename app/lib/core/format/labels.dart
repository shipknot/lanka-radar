/// Short names for Ceylon Petroleum Corporation's products, as the gazettes and
/// CEYPETCO name them ("Lanka Petrol 92 Octane" reads "Petrol 92"), checked in
/// this order. Only petrol 95 is sold as Euro 4: a gazette that says "92 Octane
/// Euro 4" (2513/03) means it.
const _fuels = [
  ('petrol 92 octane euro 4', 'Petrol 95'),
  ('petrol 92', 'Petrol 92'),
  ('petrol 95', 'Petrol 95'),
  ('super diesel', 'Super diesel'),
  ('auto diesel', 'Diesel'),
  ('industrial kerosene', 'Industrial kerosene'),
  ('kerosene', 'Kerosene'),
];

/// A key number's label, shortened where a long official name has a common one.
String shortLabel(String label) {
  final lower = label.toLowerCase();
  for (final (key, name) in _fuels) {
    if (lower.contains(key)) {
      return name;
    }
  }
  return label.startsWith('Lanka ') ? label.substring('Lanka '.length) : label;
}

/// Plain names for goods in the Central Bank's report that it lists by origin
/// or kind: "Kekulu (White)" is white kekulu.
const _foods = {
  'Red Onion (Local)': 'Red onion, local',
  'Red Onion (Imp)': 'Red onion, imported',
  'Big Onion (Local)': 'Big onion, local',
  'Big Onion (Imp)': 'Big onion, imported',
  'Potato (Local)': 'Potato, local',
  'Potato (Imp)': 'Potato, imported',
  'Dried Chilli (Imp)': 'Dried chilli',
  'Green Chilli': 'Green chilli',
  'Coconut (Avg.)': 'Coconut',
  'Red Dhal': 'Red dhal',
  'Sugar (White)': 'Sugar',
  'Egg (White)': 'Egg',
  'Katta (Imp)': 'Dried katta',
  'Sprat (Imp)': 'Dried sprats',
  'Banana (Sour)': 'Sour banana',
  'Apple (Imp)': 'Apple',
  'Orange (Imp)': 'Orange',
  'Kekulu (White)': 'White kekulu',
  'Kekulu (Red)': 'Red kekulu',
  'Kekulu (White) (Imp)': 'White kekulu, imported',
  'Nadu (Imp)': 'Nadu, imported',
  'Ponni Samba (Imp)': 'Ponni samba',
};

/// A good's name in the Central Bank's report as people say it; one the app
/// doesn't know stays as printed.
String foodName(String printed) => _foods[printed] ?? printed;

const _unit = r'(kg|g|ml|l|litres?)';
final _sizeRange = RegExp(
  '^([\\d.]+) ?$_unit ?- ?([\\d.]+) ?$_unit\$',
  caseSensitive: false,
);
final _sizeLast = RegExp('^(.*\\D) ([\\d.]+) ?$_unit\$', caseSensitive: false);

/// What a price order's row covers, as a shop would say it: "Tuna 155g" reads
/// "Tuna, 155 g". A range of sizes goes by its smallest, with the rest beside
/// it: "1 litre", up to 1.499 litres.
({String name, String? upTo}) orderedGood(String label) {
  if (_sizeRange.firstMatch(label) case final range?) {
    return (
      name: _size(range[1]!, range[2]!),
      upTo: 'up to ${_size(range[3]!, range[4]!)}',
    );
  }
  if (_sizeLast.firstMatch(label) case final sized?) {
    return (name: '${sized[1]}, ${_size(sized[2]!, sized[3]!)}', upTo: null);
  }
  return (name: label, upTo: null);
}

String _size(String number, String unit) => switch (unit.toLowerCase()) {
  'l' || 'litre' || 'litres' => '$number ${number == '1' ? 'litre' : 'litres'}',
  final small => '$number $small',
};
