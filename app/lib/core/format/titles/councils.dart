import 'dart:math' as math;

import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/titles/issuers.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

// The Election Commission's notices name a section of an ordinance. What each
// section is for was read from the gazettes themselves: 66A and 66B declare who
// fills a council's vacant seat, 10A that a member has lost theirs, 66(2) who
// was returned.

RegExp _words(String pattern) => RegExp(pattern, caseSensitive: false);

/// A council's name, with its kind in full or as the lists shorten it.
final _council = _words(
  r"(?<![\w'-])"
  r'((?:(?!(?:a|an|at|by|for|in|of|that|the|chapter|member|memeber|members'
  r'|office|ordinance|section|under|vacanc(?:y|ies))\b)'
  r"(?:[a-z][\w']*(?:-\w+)?|-) )+?)"
  r'(?:(prad\w+ sab\w+)|(urban council)|(munici\w+ council)'
  r'|\b([pum])[./ ]{0,2}[cs]\b)',
);
final _leading = _words(r'^(?:- |and )+');

/// "Manmunai West (Vavunatheevu)": the town, in the middle of the name.
final _town = _words(r' \([a-z]{4,}\)');

const _pradeshiya = 'Pradeshiya Sabha';
const _urban = 'Urban Council';
const _municipal = 'Municipal Council';

/// The councils [text] names.
List<String> _councilsIn(String text) => {
  for (final match in _council.allMatches(text.replaceAll(_town, '')))
    [
      nameCase(match[1]!.trim().replaceFirst(_leading, '')),
      switch (match[5]?.toLowerCase()) {
        'p' => _pradeshiya,
        'u' => _urban,
        'm' => _municipal,
        _ when match[2] != null => _pradeshiya,
        _ when match[3] != null => _urban,
        _ => _municipal,
      },
    ].join(' '),
}.toList();

final _lostSeat = _words(r'\bsection ?10 ?a\b|\bvacated\b|\bceased to be\b');
final _bothChairs = _words(r'\b66 ?c\b');
final _emptyChair = _words(r'\b66\)? ?\(?g\b');
final _filled = _words(r'\bfilling\b.*\bvacanc|\bfilling\b.*\bmember\b');
final _returned = _words(r'\b66 ?\(2\)|\belected\b');
final _several = _words(r'\b0?[2-9] members?\b');
final _office = _words(
  r'\b(vice chairman|chairman|deputy mayor|mayor|member)\b',
);

/// Notices about Parliament and the registers, by what names them.
final _national = [
  (_words(r'\b98 ?\(8\)'), 'Number of MPs for each district'),
  (_words(r'\barticle 99\b|\bparagraph 13\b|\bsection 64\b'), _seatFilled),
  (_words('electoral registers'), 'Revision of electoral registers'),
  (_words('symbols'), 'Symbols of political parties'),
  (
    _words(r'political parties|\bsection 7 ?\(4\)|\bsection 8 ?\(9\)'),
    _parties,
  ),
];
const _seatFilled = 'Vacancy in Parliament filled';
const _parties = 'Recognised political parties';

/// An election that is called or moved, where the other notices are about seats
/// and registers.
final _called = _words(
  r'\bnominations?\b|\bpoll(?:ing)?\b|\breferendum\b'
  r'|\b(?:presidential|provincial councils?) elections?\b',
);

/// Whether [item], an election notice, is news and not routine.
bool callsElection(FeedItem item) =>
    _called.hasMatch('${item.headlineEn} ${item.data['title'] ?? ''}');

/// Chapter 262, the Local Authorities Elections Ordinance.
final _localElections = _words(r'\b262\b|\blocal (?:authorities|government)\b');

String _newOffice(String title, {required bool several}) {
  final office = _office.firstMatch(title)?[1]?.toLowerCase() ?? 'member';
  return 'New $office${several ? 's' : ''}';
}

/// An election or local council notice: "New member, Mannar Pradeshiya Sabha".
CardLines councilLines(FeedItem item) {
  final pdf = switch (item.data['title']) {
    final String title => plainWords(title),
    _ => '',
  };
  // The list's own words; some have them in the issuer's place.
  final list = plainWords(
    item.headlineEn == item.data['title'] ? item.issuer ?? '' : item.headlineEn,
  );
  final said = '$pdf $list';
  final number = item.data['number'];
  final detail = [
    ?shortIssuer(item.issuer),
    if (number is String) 'gazette $number',
  ].join(', ');

  if (callsElection(item)) {
    return (title: displayHeadline(item), detail: detail);
  }
  for (final (words, title) in _national) {
    if (words.hasMatch(said)) {
      return (title: title, detail: detail);
    }
  }
  // The PDF's title is about the first of a gazette's notices and spells the
  // council right; the list says when there are two.
  final own = pdf.isEmpty ? list : pdf;
  final named = _councilsIn(own);
  final listed = _councilsIn(list);
  final lost = _lostSeat.hasMatch(own);
  final others =
      (lost ? named.length : math.max(named.length, listed.length)) - 1;
  final what = switch (said) {
    _ when lost => 'Seat vacated',
    _ when _bothChairs.hasMatch(said) => 'New chairman and vice chairman',
    _ when _emptyChair.hasMatch(said) => 'Vice chairman vacancy',
    _ when _filled.hasMatch(said) => _newOffice(
      own,
      several: others > 0 || _several.hasMatch(list),
    ),
    _ when _returned.hasMatch(said) => 'Elected members',
    _ => null,
  };
  if ((what, named.firstOrNull ?? listed.firstOrNull) case (
    final what?,
    final council?,
  )) {
    return (
      title: '$what, $council${others > 0 ? ' and $others more' : ''}',
      detail: detail,
    );
  }
  return (
    title: _localElections.hasMatch('$said ${item.headlineTa ?? ''}')
        ? 'Local council notice'
        : displayHeadline(item),
    detail: detail,
  );
}
