import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/psc_jobs.dart';

import '../../helpers/fake_sources.dart';

void main() {
  // What the site's own search finds for "application": ten calls and four
  // other announcements, two of them of calls cancelled.
  final page = fixture('psc_calls.html');

  test('makes an item of each call for applications', () {
    final calls = parsePscCalls(page);

    expect(
      [for (final call in calls) call['published']],
      [
        '2026-01-23',
        '2025-11-13',
        '2024-07-03',
        '2023-09-15',
        '2023-09-04',
        '2023-08-07',
        '2023-07-21',
        '2023-07-06',
        '2023-04-28',
        '2022-12-14',
      ],
    );
    expect(calls.first, {
      'id':
          'jobs-psc-2026-01-23-calling-application-for-the-post-of-additional-'
          'secretary-establishments-office-of-the-public-service-commission',
      'source': 'jobs',
      'topic': 'jobs',
      'issuer': 'Public Service Commission',
      'headline': {
        'en':
            'Calling application for the post of Additional Secretary '
            '(Establishments) - Office of the Public Service Commission',
      },
      'published': '2026-01-23',
      'links': {
        'pdf_en':
            'https://psc.gov.lk/images/latest_document/psc_announcements/2026/'
            '1769140192-Edited-English-ADDITIONAL-SECRETARY-NOTIFICATION.pdf',
        'page': '$pscPage',
      },
      'alert': true,
    });
  });

  test('the lists of people already appointed are not jobs', () {
    expect(parsePscCalls(fixture('psc_announcements.html')), isEmpty);
  });

  test('a call whose PDF was put up again is the same item', () {
    final again = parsePscCalls(
      page.replaceAll(
        '1769140192-Edited-English-ADDITIONAL-SECRETARY-NOTIFICATION',
        '649b62ae394a84309e7e1b2e25a81b84',
      ),
    ).first;

    expect(again['id'], parsePscCalls(page).first['id']);
    expect(
      (again['links']! as Map<String, Object?>)['pdf_en'],
      endsWith('/2026/649b62ae394a84309e7e1b2e25a81b84.pdf'),
    );
  });

  test("a title is read without the site's line breaks and escapes", () {
    final call = parsePscCalls(
      page.replaceFirst(
        '>Calling application for the post of Additional Secretary',
        '>\n Calling applications for\n Teacher&#039;s &amp; Clerk&#039;s posts',
      ),
    ).first;

    expect(
      (call['headline']! as Map<String, Object?>)['en'],
      startsWith("Calling applications for Teacher's & Clerk's posts (Est"),
    );
  });

  test('a page without announcements is an error', () {
    expect(
      () => parsePscCalls('<html><body>Maintenance</body></html>'),
      throwsFormatException,
    );
  });

  test('knows the other ways to call for applications', () {
    for (final title in [
      // From the site.
      'Filling vacancies in the post of Assistant Secretary in the Office of '
          'the Public Service Commission',
      // As other offices write it.
      'Applications are invited for the post of Legal Officer',
    ]) {
      expect(isPscCall(title), isTrue, reason: title);
    }
  });
}
