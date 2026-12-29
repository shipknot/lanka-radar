/// What a row says about a notice: what it is, then who it is from or what
/// kind it is.
typedef CardLines = ({String title, String? detail});

// The lists and the PDFs write the same things in capitals or not, with
// ligatures, stray spaces and misspellings. Rows need one plain text of them; a
// notice's own page keeps the official words.

/// Marks that aren't on a keyboard, by code point, and what to read for them.
final _marks = {
  for (final (code, plain) in const [
    (0xA0, ' '),
    (0x2013, '-'),
    (0x2014, '-'),
    (0x2018, "'"),
    (0x2019, "'"),
    (0x201C, '"'),
    (0x201D, '"'),
    (0xFB00, 'ff'),
    (0xFB01, 'fi'),
    (0xFB02, 'fl'),
  ])
    String.fromCharCode(code): plain,
};
final _mark = RegExp('[${_marks.keys.join()}]');

final _spaces = RegExp(r'\s+');

/// A space inside a bracket or before a comma.
final _stray = RegExp(r'(?<=\() | (?=[),.])');

/// Misspellings of the lists that would show in a title. One with capitals of
/// its own keeps them; the others take the case they are written in.
const _typos = {
  '0f': 'of',
  'argument regulations': 'agreement regulations',
  'bureay': 'bureau',
  'cocacola': 'Coca-Cola',
  'commision': 'commission',
  'commotion': 'commission',
  'concellation': 'cancellation',
  'cor -operation': 'corporation',
  'councial': 'council',
  'culture affairs': 'cultural affairs',
  'found transfers': 'fund transfers',
  'framwork': 'framework',
  'jus tice': 'justice',
  'leavy': 'levy',
  'minsitry': 'ministry',
  'minstry': 'ministry',
  'natioanl': 'national',
  'p.l.c': 'plc',
  'petrolium': 'petroleum',
  'plantattaions': 'plantations',
  's/l': 'Sri Lanka',
  'srl lanka': 'sri lanka',
  'trust found': 'trust fund',
};
final _typo = RegExp(
  '\\b(?:${_typos.keys.map(RegExp.escape).join('|')})\\b',
  caseSensitive: false,
);

/// [text] as its writer meant it.
String plainWords(String text) => text
    .replaceAllMapped(_mark, (match) => _marks[match[0]]!)
    .replaceAll(_spaces, ' ')
    .replaceAll(_stray, '')
    .trim()
    .replaceAllMapped(_typo, (match) {
      final written = match[0]!;
      final meant = _typos[written.toLowerCase()]!;
      return switch (written) {
        _ when meant != meant.toLowerCase() => meant,
        _ when written == written.toUpperCase() => meant.toUpperCase(),
        _ when written[0] == written[0].toLowerCase() => meant,
        _ => meant.split(' ').map(capitalised).join(' '),
      };
    });

/// [text] starting with a capital.
String capitalised(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
