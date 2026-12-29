import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/job_gazettes.dart';

void main() {
  test('the gazettes come newest first, with the languages that are out', () {
    final gazettes = jobGazettesFrom('''
{"gazettes": [
  {"week": "2026-12-04", "links": {"pdf_en": "https://x/E.pdf", "pdf_si": "https://x/S.pdf"}},
  {"week": "2026-12-18", "links": {"pdf_si": "https://x/S2.pdf", "pdf_ta": null}}
]}''');

    expect(gazettes, [
      JobGazette(
        week: DateTime(2026, 12, 18),
        links: const {'pdf_si': 'https://x/S2.pdf'},
      ),
      JobGazette(
        week: DateTime(2026, 12, 4),
        links: const {'pdf_en': 'https://x/E.pdf', 'pdf_si': 'https://x/S.pdf'},
      ),
    ]);
    expect(gazettes.map((gazette) => gazette.inEnglish), [false, true]);
  });

  test('one is out when its first language was put up, by the file names', () {
    // Sinhala first, Tamil a day later.
    final gazette = JobGazette(
      week: DateTime(2026, 12, 18),
      links: const {
        'pdf_ta': 'https://x/2025/I-IIA(T)_1787985000.pdf',
        'pdf_si': 'https://x/2025/I-IIA(S)_1787898600.pdf',
      },
    );
    expect(gazette.out, DateTime.fromMillisecondsSinceEpoch(1787898600 * 1000));
    expect(
      JobGazette(
        week: DateTime(2026, 12, 18),
        links: const {'pdf_si': 'https://x/S2.pdf'},
      ).out,
      DateTime(2026, 12, 18),
    );
  });

  test('without the dataset there are none', () {
    expect(jobGazettesFrom(null), isEmpty);
    expect(jobGazettesFrom('{}'), isEmpty);
  });
}
