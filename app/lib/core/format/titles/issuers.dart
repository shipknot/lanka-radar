import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

RegExp _words(String pattern) => RegExp(pattern, caseSensitive: false);

const _bribery =
    'Commission to Investigate Allegations of Bribery or Corruption';

/// Offices the lists write in several ways, or run a notice's title on after.
final _offices = [
  (_words(r'^elections? commission|^commission of elections'), _elections),
  (_words(r'^imports and exports'), 'Imports and Exports Control Department'),
  (_words('^central bank'), 'Central Bank of Sri Lanka'),
  (_words('^department of examinations'), 'Department of Examinations'),
  (_words('^ministry of labour'), 'Ministry of Labour'),
  (_words('^department of labour|^labour depart'), 'Department of Labour'),
  (_words(r'^public services? commission$'), 'Public Service Commission'),
  (_words('bribery or corruption'), _bribery),
  (_words('inland revenue'), 'Inland Revenue Department'),
  (_words('registrar general'), "Registrar General's Department"),
  (_words('excise department|department of excise'), 'Excise Department'),
  (_words(r'^sri lanka railway\b'), 'Sri Lanka Railway Department'),
];
const _elections = 'Election Commission';

final _ministryOf = _words(r'^m/ ?of\b');
final _departmentOf = _words(r'^de\. of\b');

/// A ministry with one of its departments after it, which is who publishes.
final _department = _words(r'^ministry of .+? (department of .+)$');

/// Who published a notice, tidied; null when the list names nobody.
String? issuerName(String? issuer) {
  if (issuer == null || issuer == 'Examination Notice') {
    return null;
  }
  final name = plainWords(issuer)
      .replaceFirst(_ministryOf, 'Ministry of')
      .replaceFirst(_departmentOf, 'Department of')
      .replaceAll('&', 'and');
  for (final (words, office) in _offices) {
    if (words.hasMatch(name)) {
      return office;
    }
  }
  return nameCase(_department.firstMatch(name)?[1] ?? name);
}

/// How much longer than the office's name the list's text for it may be before
/// it says more than who published.
const _runsOn = 14;

/// What the list says in the publisher's place, when it runs a notice's title
/// on there: "Election Commission filling of a vacancy in ...".
String? listedAs(String? issuer) {
  final name = issuerName(issuer);
  return name == null || issuer!.length <= name.length + _runsOn
      ? null
      : plainWords(issuer);
}

/// The most of a name that fits a row's second line.
const _rowLength = 42;

final _country = RegExp(
  r'^(?:The |Sri Lanka (?=.* (?:Department|Service)$))| of Sri Lanka$',
);

/// "Ministry of Education, Higher Education and ...": what a long name starts
/// with, before its other subjects.
final _subject = RegExp(
  r'^(?:(Ministry|Department) of )?(.+?)(?:,| and ).+?( Department)?$',
);

/// The same, short enough for a row: "Ministry of Education", "Fisheries
/// Department", "Bribery Commission".
String? shortIssuer(String? issuer) {
  final name = issuerName(issuer);
  if (name == null) {
    return null;
  }
  if (name == _bribery) {
    return 'Bribery Commission';
  }
  final short = name.replaceAll(_country, '');
  final subject = short.length > _rowLength ? _subject.firstMatch(short) : null;
  return switch (subject) {
    null => short,
    final it when it[1] == 'Ministry' => 'Ministry of ${it[2]}',
    final it when it[1] != null || it[3] != null => '${it[2]} Department',
    _ => short,
  };
}
