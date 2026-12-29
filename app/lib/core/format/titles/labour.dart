import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/titles/issuers.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

// Labour gazettes name an old act and a section. An order under section 4(1)
// sends a dispute to arbitration and its revocation takes that back; what else
// comes under the Industrial Disputes Act are collective agreements and awards,
// which the title alone doesn't tell apart.

RegExp _words(String pattern) => RegExp(pattern, caseSensitive: false);

final _wagesBoard = _words(
  r'(?<!\babolition of (?:the )?)\bwages boards? for (?:the )?(.+? trade)\b',
);
final _allowance = _words(
  r'\ballowance pay\w+ to workers(?: in the (.+?) growing)?',
);
final _shops = _words(r'\bshop and office employees\b');
final _agreement = _words(
  r'\bcollective agreement\b(?: entered into between (.+?)(?= - |,| of the one))?',
);
final _dispute = _words(r'\bindustrial disputes?\b(?! act)|\bsection 4 ?\(1\)');
final _disputesAct = _words(r'\bindustrial disputes act\b');
final _toArbitration = _words(r'\border under section 4 ?\(1\)');
final _cancelled = _words(r'\brevocation of order\b');

/// A labour gazette: "Wages board for the engineering trade", "Labour dispute
/// at Lanka Salt Limited".
CardLines labourLines(FeedItem item) {
  final pdf = switch (item.data['title']) {
    final String title => plainWords(title),
    _ => '',
  };
  final list = plainWords(displayHeadline(item));
  final said = '$pdf $list';
  final office = shortIssuer(item.issuer);
  final number = item.data['number'];
  // Several come out on one day under the same words.
  final numbered = [
    ?office,
    if (number is String) 'gazette $number',
  ].join(', ');

  if (_wagesBoard.firstMatch(said)?[1] case final trade?) {
    return (
      title: 'Wages board for the ${trade.toLowerCase()}',
      detail: office,
    );
  }
  if (_allowance.firstMatch(said) case final it?) {
    final crops = it[1]?.toLowerCase();
    return (
      title: 'Allowance for ${crops == null ? '' : '$crops '}workers',
      detail: office,
    );
  }
  if (_shops.hasMatch(said)) {
    return (title: 'Shop and office employees regulations', detail: office);
  }
  if (_agreement.firstMatch(said) case final it?) {
    return (
      title: ['Collective agreement', ?it[1]].join(' at '),
      detail: it[1] == null ? numbered : office,
    );
  }
  if (_dispute.hasMatch(said) || _toArbitration.hasMatch(said)) {
    final cancelled = _cancelled.hasMatch(said);
    final sent = !cancelled && _toArbitration.hasMatch(said);
    final employers = _employersIn('${item.issuer} ${item.headlineEn}');
    if (employers.isEmpty) {
      return (
        title: cancelled
            ? 'Arbitration of a labour dispute cancelled'
            : sent
            ? 'Labour dispute sent to arbitration'
            : 'Labour dispute',
        detail: numbered,
      );
    }
    final more = employers.length - 1;
    return (
      title: more == 0
          ? 'Labour dispute at ${employers.first}'
          : 'Disputes at ${employers.first} and $more more',
      detail: [
        if (cancelled) 'Arbitration cancelled',
        if (sent) 'Sent to arbitration',
        ?office,
      ].join(', '),
    );
  }
  if (_disputesAct.hasMatch(said)) {
    return (title: 'Industrial Disputes Act notice', detail: numbered);
  }
  return (title: displayHeadline(item), detail: office);
}

final _parties = RegExp(
  r'dispute between(.+)$',
  caseSensitive: false,
  dotAll: true,
);
final _nextDispute = RegExp(r'\n|(?:^|\s)\d ?[).]');
final _side = _words(r',? and |, ');
final _workers = _words(r'\b(?:union|society|soceity|workers|employees)\b');
final _employer = _words(
  r'\b(?:ltd|limited|plc|company|corporation|authority|board|bank|fund|bureau'
  r'|council|department|institute|university|beverages|engineering|supplies)\b',
);
final _limited = _words(r'\(? ?(pvt|private) ?\)? ?\(?(ltd|limited)\)?\.?');
final _ends = RegExp(r'^[\s,.\d)(]+|[\s,.]+$');

/// The employers in a list's "Industrial Dispute between A and B", never the
/// people: an organisation on either side that isn't a union or a society.
List<String> _employersIn(String list) {
  final parties = _parties.firstMatch(list)?[1];
  if (parties == null) {
    return const [];
  }
  final found = <String, String>{};
  for (final dispute in parties.split(_nextDispute)) {
    final text = plainWords(dispute).replaceAll(_ends, '');
    final at = _side.firstMatch(text);
    final sides = at == null
        ? [text]
        : [text.substring(at.end), text.substring(0, at.start)];
    for (final side in sides) {
      if (_employer.hasMatch(side) && !_workers.hasMatch(side)) {
        final name = nameCase(side.replaceAll(',', '')).replaceAllMapped(
          _limited,
          (match) => '(Pvt) ${capitalised(match[2]!.toLowerCase())}',
        );
        found.putIfAbsent(name.toLowerCase(), () => name);
        break;
      }
    }
  }
  return [...found.values];
}
