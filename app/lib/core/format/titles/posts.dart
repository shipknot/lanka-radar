import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/titles/issuers.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

// Vacancies, recruitment exams, efficiency bars and courses, from the weekly
// gazette and the Public Service Commission. Their titles say in one breath how
// a post is filled, its name, grade and category, where it is and the year; a
// row needs the post and the place.

RegExp _words(String pattern) => RegExp(pattern, caseSensitive: false);

/// The year, the stream and the round at the end of a title.
final _tail = _words(
  r'(?:[ -]*(?:\(?20\d\d(?:/(?:20)?\d\d)?\)?|\(?open(?: basis| stream)?\)?'
  r'|merit stream|\(ii\)|\(main intake\)|\w+ round|appointment date.*'
  r'|\d+ posts?))+$',
);
final _bracket = RegExp(r' ?\(([^)]*)\)');

/// What became of one that was open before, which matters more than its name.
final _since = _words(
  r'\b(?:cancel|postpon|withdr[ae]w|suspen[ds]|corrigend)'
  r'|\bamend(?:ed|ment)\b|\bresults?\b',
);

/// Those who recruit for other offices, so a post needs its office beside it.
const _recruiters = {'Public Service Commission', 'Constitutional Council'};

/// A vacancy, a recruitment or bar exam, or a course: "Marine Engineer",
/// "Scientific Service, Grade III", "Third efficiency bar exam, Grama Niladhari
/// Service".
CardLines postLines(FeedItem item) {
  final full = nameCase(plainWords(displayHeadline(item)))
      .replaceAll(_agrarian, 'of Agrarian Development')
      .replaceAll(_health, 'Health and Mass Media')
      .replaceAllMapped(_medium, (match) => ' (${match[1]})');
  final text = full.replaceFirst(_tail, '');
  if (_since.hasMatch(full) && !_closing.hasMatch(full)) {
    return _whole(item);
  }
  return _barExam(item, text) ??
      _registrationExam(item, text) ??
      _course(item, full, text) ??
      _forces(text) ??
      _commonExam(text) ??
      _vacancy(item, full, text);
}

/// The official title, for one that says more than the rules know.
CardLines _whole(FeedItem item) =>
    (title: displayHeadline(item), detail: _from(item));

/// Offices whose names are sometimes left half finished.
final _agrarian = RegExp(r'\bof Agrarian\b(?! (?:Development|Services))');
final _health = RegExp(r'\bHealth and Mass\b(?! Media)');
final _medium = RegExp(r'(?: -)? (Sinhala|Tamil|English) Medium\b');

/// The second line: what [kind] it is, and the [place] or else who published it.
String _from(FeedItem item, {String? kind, String? place}) {
  final parts = [?kind, ?(place ?? shortIssuer(item.issuer))];
  return parts.isEmpty ? 'Job gazette' : parts.join(', ');
}

// Vacancies and recruitment exams.

final _postOf = _words(
  r'\bposts? of (?:the )?(?:grade [ivx]+ (?:of |in )?(?:the )?)?(.+)$',
);

/// What is recruited for when no "post of" says it: a service, or a category.
final _recruitment = _words(
  r'\brecruitment(?: (?:to|for|of|on|in|under|the|an?|open|contract|basis'
  r'|stream|vacancies|departmental|posts?|officers to|training grade'
  r'|grade [ivx]+))* (.+)$',
);

/// A title that is only the post and its grade: "Technical Officer - Grade III".
final _graded = _words(r'^([^-,]+?)(?: -|,) grade [ivx]+\b');

/// What may come before a post's name and say no more than that it is open. A
/// row can't leave out "Merit list for the".
final _usual = _words(
  r'^(?:(?:the|an?|open|limited|common|internal|direct|written|competitive'
  r'|examinations?|interview|recruitment|appointments?|recommendation|training'
  r'|period|notification|notice|publishing|filling|applications?|are'
  r'|call(?:ing|ed)?|invit(?:ing|ed)|vacanc(?:y|ies)|posts?|contract|basis'
  r'|stream|grade|class|[ivx]+|of|on|to|for|in|by|under|and)\b|[^a-z])*$',
);

/// Where a post's name ends: at its grade, its category or its office.
final _end = _words(
  r'[ ,-]*(?:\b(?:trainee )?(?:grade|class)\b'
  r'|\b(?:in(?! charge)|at|to|for|on|under|belonging)\b'
  r'|\bexecutive (?:service|officer) category\b'
  r'|\bof (?:sri lanka|management assistant)\b'
  r'|\bof the (?=.*\b(?:department|ministry|commission|council|board|category'
  r'|planetarium|service)\b)'
  r'|\b(?:department|ministry) of\b'
  r'| - ).*$',
);

/// "/ Additional Marriages": another name for the same, up to a bracket.
final _alternative = RegExp(r'/ [A-Z][^(]*?(?= ?\(|$)');

/// A bracket that tells posts apart: "(Biomedical)", not "(Grade III)".
final _oneWord = RegExp(r'^(?!Departmental$|General$|Open$)[A-Z][a-z]+$');

final _service = RegExp(
  r"^(?:Sri Lanka )?([A-Z][\w']*(?: (?:and )?[A-Z][\w']*)* Services?)\b"
  r'(?! Category)',
);
final _grade = _words(r'\bgrade ([ivx]+)\b');
final _category = _words(
  r'^(?:primary|supervisory|management assistant)\b.*?\bcategory\b',
);
final _namedInCategory = RegExp(r'\(([A-Z][\w ]+)\) Posts?$');
final _organisation = _words(
  r'^(?:the )?(?:department|ministry) of [^-]+$'
  r'|^[^,-]+ (?:department|board|council)$',
);
final _vacanciesAt = _words(r'\bvacancies (?:in|at) (?:the )?(.+)$');
final _vacantPosts = _words(r"^(.+?)'? posts\b");
final _calling = _words(r'^(?:notice )?call(?:ing)? for applications$');
final _closing = _words(
  r'\b(exten\w+|amend\w+) (?:of )?(?:the )?closing date\b',
);
final _members = _words(
  r'^(?:appointment|recommendation)\b.*? members (?:to|of) (?:the )?'
  r'(.+?)(?: \(|$)',
);

CardLines _vacancy(FeedItem item, String full, String text) {
  final place = _placeIn(text);
  final office = shortIssuer(item.issuer);
  final closing = _closing.firstMatch(text)?[1]?.toLowerCase();
  final kind = closing == null
      ? _examKind(full) ?? _insideKind(full)
      : 'New closing date';
  final match =
      _postOf.firstMatch(text) ??
      _recruitment.firstMatch(text) ??
      _graded.firstMatch(text);
  if (match != null &&
      closing == null &&
      !_usual.hasMatch(text.substring(0, match.start))) {
    return _whole(item);
  }
  final named = match?[1];

  if (_namedInCategory.firstMatch(text)?[1] case final post?) {
    return (title: post, detail: _from(item, kind: kind, place: place));
  }
  if (_members.firstMatch(text)?[1] case final board?) {
    return (title: 'Members of the $board', detail: _from(item));
  }
  if (named != null) {
    if (_category.firstMatch(named)?[0] case final category?) {
      return (
        title: '${_categoryName(category)} posts',
        detail: _from(item, kind: kind, place: place),
      );
    }
    if (_service.firstMatch(named)?[1] case final service?) {
      final grade = _grade.firstMatch(text)?[1];
      final elsewhere = place != null && place != service ? place : null;
      return (
        title: grade == null ? service : '$service, Grade $grade',
        detail: office == service && elsewhere == null
            ? kind ?? _from(item)
            : _from(item, kind: kind, place: elsewhere),
      );
    }
  } else {
    if (_vacanciesAt.firstMatch(text)?[1] case final at?) {
      return switch (_vacantPosts.firstMatch(at)?[1]) {
        null => (title: 'Vacancies', detail: shortIssuer(at)),
        final posts => (title: posts, detail: _from(item, kind: kind)),
      };
    }
    // With a grade it names a post too, after the office.
    if (_organisation.hasMatch(text) && !_grade.hasMatch(text)) {
      return (title: 'Vacancies', detail: shortIssuer(text));
    }
    if (_calling.hasMatch(text)) {
      return (title: 'Call for applications', detail: _from(item));
    }
    if (closing != null && _usual.hasMatch(text.replaceFirst(_closing, ''))) {
      return (
        title: closing.startsWith('exten')
            ? 'Closing date extended'
            : 'New closing date',
        detail: _from(item),
      );
    }
    return _whole(item);
  }
  final post = named
      .replaceAllMapped(
        _bracket,
        (match) => _oneWord.hasMatch(match[1]!) ? match[0]! : '',
      )
      .replaceAll(_alternative, '')
      .replaceFirst(_end, '')
      .trim();
  if (post.isEmpty) {
    return _whole(item);
  }
  // "Legal Officer" says little when the commission recruits for everyone.
  final apart =
      _recruiters.contains(office) && place != null && !_says(post, place);
  return (
    title: [capitalised(post), if (apart) place].join(', '),
    detail: _from(
      item,
      kind: kind,
      place: _recruiters.contains(office) ? null : place,
    ),
  );
}

String _categoryName(String category) {
  final lower = category.toLowerCase();
  if (lower.contains('management assistant')) {
    return lower.startsWith('supervisory')
        ? 'Supervisory Management Assistant'
        : 'Management Assistant';
  }
  if (lower.contains('unskilled')) {
    return 'Unskilled';
  }
  return _semi.hasMatch(lower) ? 'Semi-skilled' : 'Skilled';
}

final _semi = RegExp('semi[- ]*skilled');

/// Whether a post's own words already name its [place]: a Superintendent of
/// Excise is at the Excise Department.
bool _says(String post, String place) {
  final said = post.toLowerCase();
  return place
      .toLowerCase()
      .split(RegExp(r"[^a-z']+"))
      .any((word) => !_plainOffice.contains(word) && said.contains(word));
}

const _plainOffice = {
  '',
  'and',
  'commission',
  'department',
  'for',
  'ministry',
  'of',
  'the',
};

/// The office a post is in: the last one named, but not one it comes "under".
final _place = RegExp(
  r'^.*(?:'
  r'(?<!under )(?<!under the )\b'
  r'((?:Department|Ministry) of (?!Sri Lanka)(?:the )?[A-Z].*?'
  r'|Commission to Investigate Allegations of Bribery or Corruption)'
  r'|(?<=\b(?:of|in|at)(?: the)? )'
  r"([A-Z][\w']*(?: (?:and |of )?[A-Z][\w']*)*?"
  r' (?:Department|Ministry|Council|Board|Planetarium)(?: of Sri Lanka)?'
  r"|Sri Lanka [A-Z][\w']*(?: (?:and )?[A-Z][\w']*)* Service(?! Category))"
  r')(?=$|,? - |,? (?:under|on|Grade)\b|/)',
);

String? _placeIn(String text) {
  final match = _place.firstMatch(text.replaceAll(_bracket, ''));
  return shortIssuer(match?[1] ?? match?[2]);
}

final _exam = _words(
  r'\b(?:(open|limited|common) )?(?:written )?competitive examination\b'
  r'(.*\bon (?:an )?open basis\b)?',
);

/// Who may sit a recruitment exam, when the title says it is one.
String? _examKind(String text) => switch (_exam.firstMatch(text)) {
  null => null,
  final it when it[2] != null => 'Open exam',
  final it => '${capitalised((it[1] ?? 'competitive').toLowerCase())} exam',
};

final _inside = _words(
  r'\b(limited|internal) recruitment\b|\brecruitment \((limited|internal)\)'
  r'|\b(merit stream)\b',
);

/// Posts for those in the service already, when no exam says so.
String? _insideKind(String text) => switch (_inside.firstMatch(text)) {
  null => null,
  final it when it[3] != null => 'Merit stream',
  final it => '${capitalised((it[1] ?? it[2])!.toLowerCase())} recruitment',
};

// Exams and courses of other kinds.

final _bar = _words(
  r'\b(?:(\w+) )?(efficiency bar examinations?|bar examinations of efficiency)'
  r'\b(?: (i{1,3})\b)?',
);
const _ordinals = {
  '1st': 'First',
  'first': 'First',
  'i': 'First',
  '2nd': 'Second',
  'second': 'Second',
  'ii': 'Second',
  '3rd': 'Third',
  'third': 'Third',
  'iii': 'Third',
};
final _barService = RegExp(
  r"\b(?:Sri Lanka )?((?:(?!Officers)[A-Z][\w']* (?:and )?)+Services?)\b(?! Category)",
);
final _barCategory = RegExp(r'"([^"]+)" Service Category');
final _barFor = _words(
  r'\bfor (?:grade [ivx]+ )?(.+?)(?= (?:in|of) the |,|$)(,)?',
);
final _class = _words(r'\bclass (\d)\b');

/// An exam officers pass to rise in their service.
CardLines? _barExam(FeedItem item, String text) {
  final bar = _bar.firstMatch(text);
  if (bar == null) {
    return null;
  }
  final said = text.replaceAll(_bracket, '');
  final after = said.substring(said.indexOf(bar[2]!));
  final which =
      _ordinals[bar[1]?.toLowerCase()] ?? _ordinals[bar[3]?.toLowerCase()];
  final many = bar[2]!.toLowerCase().contains('examinations');
  final exam = many ? 'efficiency bar exams' : 'efficiency bar exam';
  final others = _barFor.firstMatch(after);
  final who = switch ((
    _barCategory.firstMatch(said),
    _barService.firstMatch(after),
  )) {
    (final category?, _) => '${category[1]} category',
    (_, final service?) => service[1]!.replaceFirst(
      'Information and Communication Technology',
      'ICT',
    ),
    _ when others != null =>
      '${others[1]}${others[2] == null ? '' : ' and others'}',
    _ => null,
  };
  final classes = {for (final it in _class.allMatches(after)) it[1]!}.toList()
    ..sort();
  final grade = _grade.firstMatch(after)?[1];
  return (
    title: [
      which == null ? capitalised(exam) : '$which $exam',
      ?who,
    ].join(', '),
    detail: _from(
      item,
      kind: switch (classes) {
        [] => grade == null ? null : 'Grade $grade',
        [final one] => 'Class $one',
        _ => 'Classes ${classes.join(' and ')}',
      },
    ),
  );
}

final _registration = _words(
  r'^(?:(\w+) )?examination for the registration of (.+)$',
);

CardLines? _registrationExam(FeedItem item, String text) {
  final exam = _registration.firstMatch(text);
  if (exam == null) {
    return null;
  }
  final which = _ordinals[exam[1]?.toLowerCase()];
  return (
    title:
        '${which == null ? 'Registration' : '$which registration'} exam, '
        '${exam[2]}',
    detail: _from(item),
  );
}

final _sector = _words(r'^(.+?) sector ?- ?(full|part)[- ]time courses?$');
final _nvqLevels = _words(
  r'(?:\bin (.+?)(?:/ .+?)? )?(NVQ level [\d/]+) courses\b.*?(20\d\d)?$',
);
final _nvqFor = _words(
  r'\bNVQ course for (?:the employment of (?:an? )?)?(.+)$',
);
final _orientation = _words(
  r'^recruitment of (.*?)graduates for the orientation\b.*? course'
  r'(?: for the post of (?:the )?(.+?)(?= belonging|$))?',
);
final _diploma = _words(
  r'^(?:admission to the '
  r'|([^-]*\b(?:institute|university|college|academy|department)\b[^-]*?) )?'
  r'((?:(?:higher )?national |postgraduate |advanced )?(?:diploma|certificate)'
  r' in .+?)(?: course)?$',
);
final _apprentices = _words(r'^(.+?)(?: - \w+)? apprentices? recruitment\b');

CardLines? _course(FeedItem item, String full, String text) {
  if (_sector.firstMatch(text) case final it?) {
    return (
      title: '${it[1]}, ${it[2]!.toLowerCase()}-time courses',
      detail: _from(item),
    );
  }
  if (_nvqLevels.firstMatch(full) case final it?) {
    return (
      title: [it[2]!, 'courses', ?it[3]].join(' '),
      detail: _from(item, place: it[1]),
    );
  }
  if (_nvqFor.firstMatch(text) case final it?) {
    return (title: 'NVQ course, ${it[1]}', detail: _from(item));
  }
  if (_orientation.firstMatch(text) case final it?) {
    return (
      title: 'Orientation course, ${it[2] ?? '${it[1]}graduates'}',
      detail: _from(item),
    );
  }
  if (_diploma.firstMatch(text) case final it?) {
    return (title: it[2]!, detail: _from(item, place: it[1]));
  }
  if (_apprentices.firstMatch(text) case final it?) {
    return (title: 'Apprentice recruitment', detail: it[1]);
  }
  return null;
}

final _force = RegExp(
  '^Sri Lanka (Regular ?/ ?Volunteer )?(Navy|Army|Air Force) (.+) Vacancies\$',
);
final _enlistment = _words(
  r'^enlistment (?:of )?(.+?) to (?:the )?(regular|volunteer) force of '
  r'(?:the )?(sri lanka (?:navy|army|air force))$',
);

CardLines? _forces(String text) {
  if (_enlistment.firstMatch(text) case final it?) {
    return (title: it[1]!, detail: '${it[3]}, ${it[2]!.toLowerCase()} force');
  }
  return switch (_force.firstMatch(text)) {
    null => null,
    final it => (
      title: [
        if (it[1] != null) 'Regular and Volunteer',
        it[3]!.replaceAll('&', 'and'),
      ].join(' '),
      detail: 'Sri Lanka ${it[2]}',
    ),
  };
}

final _services = RegExp(r"Sri Lanka ([A-Z][\w' ]*? Service)\b(?! Category)");

/// One exam for several services.
CardLines? _commonExam(String text) {
  final services = [for (final it in _services.allMatches(text)) it[1]!];
  if (services.length < 3) {
    return null;
  }
  final grade = _grade.firstMatch(text)?[1];
  return (
    title: '${services.first}, and ${services.length - 1} more',
    detail: [
      _examKind(text) ?? 'Recruitment',
      if (grade != null) 'Grade $grade',
    ].join(', '),
  );
}
