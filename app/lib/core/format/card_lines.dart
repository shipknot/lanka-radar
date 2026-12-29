import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/labels.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/format/titles/councils.dart';
import 'package:lanka_radar/core/format/titles/issuers.dart';
import 'package:lanka_radar/core/format/titles/labour.dart';
import 'package:lanka_radar/core/format/titles/orders.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';
import 'package:lanka_radar/core/format/titles/posts.dart';
import 'package:lanka_radar/core/format/topics.dart';

/// What a notice is, in plain words: "Petrol 92 down to Rs 399", "Marine
/// Engineer", "O/L 2026 timetable", "Wages board for the engineering trade". A
/// title no rule knows stays the official one.
String cardTitle(FeedItem item) => _linesOf(item).title;

/// The quiet line under it: who it is from, or what kind it is.
String? cardDetail(FeedItem item) => _linesOf(item).detail;

/// The topic and who a notice is from, for its notification.
String itemMeta(FeedItem item) => [
  topicLabel(item.topic),
  ?(isGasList(item) ? item.issuer : cardDetail(item)),
].join(dot);

/// Worked out once per item: a list asks again for every row it builds.
final _known = Expando<CardLines>();

CardLines _linesOf(FeedItem item) => _known[item] ??= _work(item);

CardLines _work(FeedItem item) {
  if (isGasList(item)) {
    return _gasList(item);
  }
  final numbers = item.keyNumbers;
  if (item.topic == 'prices' && numbers.isNotEmpty) {
    final more = numbers.length > 1 ? ', and ${numbers.length - 1} more' : '';
    // An order may list sizes without saying of what.
    final (:name, :upTo) = orderedGood(numbers.first.label);
    return (
      title: upTo != null && numbers.length > 1
          ? 'Maximum prices, $name to ${orderedGood(numbers.last.label).name}'
          : '${priceChange(numbers.first)}$more',
      detail: shortIssuer(item.issuer),
    );
  }
  if (item.data['group'] == 'elections') {
    return councilLines(item);
  }
  if (item.headlineEn == item.issuer) {
    return _untitled(item);
  }
  return switch (item.topic) {
    'jobs' => postLines(item),
    'exams' =>
      item.data['kind'] is String ? _examNotice(item) : postLines(item),
    'rates' => (
      title: item.headlineEn
          .replaceFirst('USD/LKR', 'Dollar')
          .replaceFirst(', to ', ', to Rs '),
      detail: shortIssuer(item.issuer),
    ),
    _ => item.data['group'] == 'labour' ? labourLines(item) : orderLines(item),
  };
}

/// A price as a change: "Petrol 92 down to Rs 399", or "Tuna 155g fixed at Rs
/// 220" when the price before isn't known.
String priceChange(KeyNumber number) {
  final name = shortLabel(number.label);
  final value = 'Rs ${amount(number.value)}';
  final previous = number.previous;
  if (previous == null) {
    return '$name fixed at $value';
  }
  if (previous == number.value) {
    return '$name stays at $value';
  }
  return '$name ${number.value < previous ? 'down' : 'up'} to $value';
}

/// An LP gas list by what it changes in the district its numbers are for, and
/// where else, when the list says what the prices were.
CardLines _gasList(FeedItem item) {
  final company = (item.issuer ?? item.headlineEn).split(' ').first;
  final since = item.effective ?? item.published;
  final from = '$company gas prices from ${longDate(since, today: since)}';
  final numbers = item.keyNumbers;
  if (numbers.isEmpty) {
    return (title: from, detail: shortIssuer(item.issuer));
  }
  final district = switch (item.data['district']) {
    final String name => name,
    _ => defaultGasDistrict,
  };
  final moved = numbers
      .where((it) => it.previous != null && it.previous != it.value)
      .firstOrNull;
  if (moved != null) {
    return (
      title: '$company gas prices changed',
      detail: '${priceChange(moved)} in $district',
    );
  }
  if (numbers.first.previous == null) {
    final size = numbers.first;
    return (
      title: from,
      detail: '${size.label} is Rs ${amount(size.value)} in $district',
    );
  }
  final changed = changedDistricts(item);
  final stays = '$district stays the same';
  return changed == 0
      ? (title: from, detail: stays)
      : (
          title: '$company gas prices changed',
          detail: '$changed ${changed == 1 ? 'district' : 'districts'}, $stays',
        );
}

/// School exams by their usual short names, matched in an exam's title.
const _exams = [
  ('ordinary level', 'O/L'),
  ('(o/l)', 'O/L'),
  ('advanced level', 'A/L'),
  ('(a/l)', 'A/L'),
  ('scholarship', 'Grade 5 Scholarship'),
  ('information technology', 'GIT'),
];
final _year = RegExp(r'\b20\d\d\b');

/// "O/L 2026" from an exam's title, if it names a school exam.
String? shortExam(String title) {
  final lower = title.toLowerCase();
  for (final (words, name) in _exams) {
    if (lower.contains(words)) {
      final year = _year.firstMatch(title)?.group(0);
      return year == null ? name : '$name $year';
    }
  }
  return null;
}

/// What names a school exam, and what its timetable adds.
final _examWords = RegExp(
  r'\b(?:general certificate of education|g\.?c\.?e|(?:ordinary|advanced) level'
  r'|[oa]/l|grade (?:5|five)|scholarship|general information technology'
  r'|examinations?|time ?table|amended|for|of|the|and)\b',
  caseSensitive: false,
);
final _letter = RegExp('[A-Za-z]');
final _amended = RegExp(r'\bamended\b', caseSensitive: false);
final _rescrutiny = RegExp(r'\bre-?scrutiny\b', caseSensitive: false);
final _dated = RegExp(r' - [\d.]+$');

/// A notice of the Department of Examinations.
CardLines _examNotice(FeedItem item) {
  final title = displayHeadline(item);
  final detail = [
    ?shortIssuer(item.issuer),
    ?_someLanguages(item),
  ].join(', in ');
  // One notice may be about two exams: "... - 2025/General Information ...".
  final exams = [for (final part in title.split('/General')) ?shortExam(part)];
  if (exams.isEmpty) {
    return (
      title: capitalised(title.replaceFirst(_dated, '').toLowerCase()),
      detail: detail,
    );
  }
  final exam = exams.join(' and ');
  final dated = item.data['kind'] == 'timetable' || item.data['days'] != null;
  return (
    title: switch (title) {
      _ when _rescrutiny.hasMatch(title) => '$exam results re-scrutiny',
      // What else it says, such as that the exam is postponed, matters most.
      _ when _letter.hasMatch(title.replaceAll(_examWords, '')) => title,
      _ when dated && _amended.hasMatch(title) => '$exam timetable changed',
      _ when dated => '$exam timetable',
      _ => '$exam exam${exams.length > 1 ? 's' : ''}',
    },
    detail: detail,
  );
}

/// A gazette the list gives no title: its number, or its Tamil title.
CardLines _untitled(FeedItem item) => (
  title: displayHeadline(item),
  detail: [?shortIssuer(item.issuer), ?_someLanguages(item)].join(', in '),
);

/// "Sinhala and Tamil", when the PDFs aren't in every language.
String? _someLanguages(FeedItem item) {
  final names = [
    for (final (link, name) in const [
      ('pdf_en', 'English'),
      ('pdf_si', 'Sinhala'),
      ('pdf_ta', 'Tamil'),
    ])
      if (item.links.containsKey(link)) name,
  ];
  return names.isEmpty || names.length == 3 ? null : names.join(' and ');
}
