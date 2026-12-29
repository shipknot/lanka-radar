/// The Public Service Commission's calls for applications. The phone reads
/// them: psc.gov.lk doesn't answer servers abroad.
library;

/// The Commission's list of announcements, its last 15.
final pscPage = Uri.parse(
  'https://psc.gov.lk/index.php/en/component/documents'
  '?view=documents&documents_type=1&Itemid=176',
);

/// Where the calls on the list the phone last read are kept, as feed items.
const pscCallsPath = 'phone/psc-calls.json';

/// How the IDs of the Commission's items start.
const pscIdPrefix = 'jobs-psc-';

final _row = RegExp(r'<tr\b.*?</tr>', dotAll: true);
final _link = RegExp(
  r'<a\b[^>]*\bhref="([^"]*/psc_announcements/[^"]+\.pdf)"[^>]*>(.*?)</a>',
  caseSensitive: false,
  dotAll: true,
);
final _published = RegExp(r'<td\b[^>]*>\s*(\d{4}-\d{2}-\d{2})\s*</td>');
final _call = RegExp(
  r'^(?:(?:call|invit)\w* .*\bapplication|'
  r'applications? .*\b(?:called|invited)\b|filling .*\bvacanc)',
  caseSensitive: false,
);
final _notInId = RegExp('[^a-z0-9]+');

/// Whether an announcement calls for applications. Few do: a "recruitment" is
/// a list of the people already appointed.
bool isPscCall(String title) => _call.hasMatch(title);

/// The feed items of the calls for applications on the list.
List<Map<String, Object?>> parsePscCalls(String page) {
  final announcements = [
    for (final row in _row.allMatches(page))
      if ((_link.firstMatch(row[0]!), _published.firstMatch(row[0]!)) case (
        final link?,
        final published?,
      ))
        (day: published[1]!, title: _plain(link[2]!), pdf: link[1]!),
  ];
  if (announcements.isEmpty) {
    throw const FormatException(
      "No announcements on the Public Service Commission's list",
    );
  }
  return [
    for (final (:day, :title, :pdf) in announcements)
      if (isPscCall(title))
        {
          // Not the PDF's name: put up again, it has another.
          'id':
              '$pscIdPrefix$day-'
              '${title.toLowerCase().replaceAll(_notInId, '-')}',
          'source': 'jobs',
          'topic': 'jobs',
          'issuer': 'Public Service Commission',
          'headline': {'en': title},
          'published': day,
          'links': {'pdf_en': '${pscPage.resolve(pdf)}', 'page': '$pscPage'},
          'alert': true,
        },
  ];
}

/// A title without its line breaks and the site's escapes.
String _plain(String title) => title
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceAll('&quot;', '"')
    .replaceAll('&#039;', "'")
    .replaceAll('&amp;', '&');
