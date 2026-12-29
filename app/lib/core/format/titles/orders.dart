import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/titles/issuers.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

// Gazettes on taxes, imports, energy and prices are titled by the act and the
// section they are made under. A row names the tax or the subject; an act it
// can say nothing more about stays the act: "Electricity Act order".

RegExp _words(String pattern) => RegExp(pattern, caseSensitive: false);

typedef _Subject = (RegExp, String Function(RegExpMatch));

/// What the words of a title, or of the PDF's own, say it is about. Checked in
/// this order.
final List<_Subject> _subjects = [
  (_words(r'\brevis\w+ .*fuel price'), (_) => 'Fuel prices revised'),
  (
    _words(r'\bconsumer price index(?:.* - (\w+ 20\d\d)$)?'),
    (it) => ['National consumer price index', ?it[1]].join(', '),
  ),
  (_words('special commodity levy'), (_) => 'Special commodity levy'),
  (_words('value added tax'), (_) => 'Value added tax'),
  (_words(r'\bexcise \(special provisions\)'), (_) => 'Excise duty'),
  (
    _words('ports and airports development levy'),
    (_) => 'Ports and airports development levy',
  ),
  (_words(r'\bexport development'), (_) => 'Cess levy'),
  (_words('stamp duty'), (_) => 'Stamp duty'),
  // Orders under the Revenue Protection Act set the duty rates.
  (_words('revenue protection order'), (_) => 'Customs import duty rates'),
  // Section 10A of the Customs Ordinance is the surcharge on that duty.
  (
    _words(r'\bcustoms? ordinance\b.*\bsection 10 ?\(?a\b'),
    (_) => 'Surcharge on customs import duty',
  ),
  (
    _words(r'\bregulations under section 101\b.*\bcustoms ordinance'),
    (_) => 'Customs regulations',
  ),
  (_words(r'\bcustoms? ordinance\b'), (_) => 'Customs order'),
  (
    _words(r'\bregulations on (prohibition of importation of goods)'),
    (it) => _sentence(it[1]!),
  ),
  (
    _words(
      r'\bimports and exports ?\(control\) regulations no\W+0*(\d+) of (20\d\d)',
    ),
    (it) => 'Import and export regulations No. ${it[1]} of ${it[2]}',
  ),
  (_words('^.*imports and exports'), (_) => 'Import and export regulations'),
  (
    _words(r'\b(foreign exchange|electricity) \((.{12,}?)\)'),
    (it) => '${_sentence(it[1]!)}: ${it[2]!.toLowerCase()}',
  ),
  (
    _words(r'\bcancellation of the licence (?:of|issued to) (.+?)(?=$| \| )'),
    (it) => '${nameCase(it[1]!)} licence cancelled',
  ),
  (
    _words(r'\bterm of the administrator appointed to (.+?)(?= under|$| \| )'),
    (it) => "Administrator's term extended, ${nameCase(it[1]!)}",
  ),
  (
    _words(
      r'\bconsumer affairs authority\b.*\bdirection\b.*?(?: no\.? ?(\d+))?$',
    ),
    (it) => it[1] == null
        ? 'Direction to manufacturers and traders'
        : 'Direction No. ${it[1]} to manufacturers and traders',
  ),
  (
    _words(r'\bannual levy under\b.*\belectricity act'),
    (_) => 'Annual levy under the Electricity Act',
  ),
  (
    _words(r'\bcertificate of exemption (.+?)(?: and 0*(\d+) others?\b.*)?$'),
    (it) =>
        'Certificate of exemption, ${it[1]}'
        '${it[2] == null ? '' : ' and ${it[2]} more'}',
  ),
  (
    _words(r'\binland revenue act\b.*? - (.+)$'),
    (it) => '${it[1]}, Inland Revenue Act',
  ),
];

/// "PROHIBITION OF IMPORTATION" as the start of a sentence.
String _sentence(String words) => capitalised(words.toLowerCase());

/// What the drafters file a gazette under, before the PDF's own title.
final _fileNumber = _words(
  r'^(?:draft |my no\. |l\. ?d\.? ?-? ?b\.? [\d/]+ (?:\(\w+\) )?)+',
);

final _act = RegExp(
  r"(?:^|\bthe |\bunder |[-|] )((?:(?:[A-Z][\w']*|\([A-Z][\w ]*\)|of|and|on|for) )+?)"
  r'(Act|Ordinance)\b',
);
final _country = _words(r'^(?:the )?sri lanka | of sri lanka$|^the ');
final _kind = _words(r'\b(order|regulations?|rules?|direction)\b');

/// What follows the act, its number and its chapter.
final _afterAct = _words(
  r'^.*?\b(?:act|ordinance)\b,? ?(?:\(chapter \d+\))?(?: ?(?:no\W*)?(?:\d+ )?(?:of )?\d{4})?'
  r'(?: \(amended\))?[ .,-]*',
);

/// "Order under Section 2", which says nothing by itself.
final _formal = _words(
  r'^(?:(?:order|regulations?|rules?|direction|notification|notice)\b'
  r' ?(?:(?:made |issued )?under\b.*)?)?[ -]*$',
);
final _opening = _words(r'^(?:publishing|issuance) of ');
final _numbered = _words(r'(?: rules?)?,? no\W+\d+ of 20\d\d$');
final _year = RegExp(r' - (20\d\d)$');

/// A gazette on taxes, imports, energy or prices: "Special commodity levy",
/// "Electricity Act order".
CardLines orderLines(FeedItem item) {
  final list = plainWords(displayHeadline(item));
  final pdf = switch (item.data['title']) {
    final String title => plainWords(title).replaceFirst(_fileNumber, ''),
    _ => '',
  };
  final office = shortIssuer(item.issuer);
  // Some lists have the subject in the issuer's place.
  final said = [if (pdf.isNotEmpty) pdf, ?item.issuer, list].join(' | ');
  for (final (words, title) in _subjects) {
    if (words.firstMatch(said) case final match?) {
      return (title: title(match), detail: office);
    }
  }

  final listed = list.replaceFirst(_fileNumber, '');
  final own = _act.hasMatch(nameCase(listed))
      ? listed.replaceFirst(_afterAct, '')
      : listed;
  if (!_formal.hasMatch(own)) {
    return (title: _tidied(own, issuerName(item.issuer)), detail: office);
  }
  final number = item.data['number'];
  final act =
      _act.firstMatch(nameCase(pdf)) ?? _act.firstMatch(nameCase(listed));
  final kind =
      (_kind.firstMatch(pdf) ?? _kind.firstMatch(listed))?[1]?.toLowerCase() ??
      'notice';
  return (
    title: [
      if (act == null)
        ?office
      else
        '${act[1]!.trim().replaceAll(_country, '')} ${act[2]}',
      kind,
    ].join(' '),
    // Only the number tells two under one act apart.
    detail: capitalised(
      [
        if (act != null) ?office,
        if (number is String) 'gazette $number',
      ].join(', '),
    ),
  );
}

/// The official words without the office's name in front, a "publishing of" or
/// the rule's number.
String _tidied(String title, String? office) {
  final name = [?office, 'of Sri Lanka '].join(' ').toLowerCase();
  final own = title.toLowerCase().startsWith(name)
      ? title.substring(name.length)
      : title;
  return capitalised(
    own
        .replaceFirst(_opening, '')
        .replaceFirst(_numbered, '')
        .replaceAllMapped(_year, (match) => ' ${match[1]}'),
  );
}
