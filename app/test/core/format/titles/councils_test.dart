import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/titles/councils.dart';

import 'titled.dart';

FeedItem election(String headline, {String? issuer, String? pdf}) => titled(
  headline,
  issuer: issuer ?? 'Elections Commission',
  pdf: pdf,
  number: '2510/19',
  data: const {'group': 'elections'},
);

String title(String headline, {String? issuer, String? pdf}) =>
    councilLines(election(headline, issuer: issuer, pdf: pdf)).title;

void main() {
  test('a seat filled names the council, and the gazette under it', () {
    const official =
        'FILLING OF A VACANCY IN THE OFFICE OF MEMBER OF THE UDAPALATHA '
        'PRADESHIYA SABHA UNDER SECTION 66A(1)(b) OF THE LOCAL AUTHORITIES '
        'ELECTIONS ORDINANCE (CHAPTER 262)';

    expect(councilLines(election(official, pdf: official)), (
      title: 'New member, Udapalatha Pradeshiya Sabha',
      detail: 'Election Commission, gazette 2510/19',
    ));
  });

  test("a council's kind may be shortened", () {
    expect(
      title(
        'Elections Commission - Filling of a Vacancy in the Office of member '
        'of the Mannar U/C',
      ),
      'New member, Mannar Urban Council',
    );
    expect(
      title(
        'Elections Commission - Filling of a vacancy in the office of member '
        'of the Vavuniya South Tamil P.S',
      ),
      'New member, Vavuniya South Tamil Pradeshiya Sabha',
    );
    expect(
      title('Filling member vacancy of Negombo M.C'),
      'New member, Negombo Municipal Council',
    );
  });

  test("a council's name without the town in brackets", () {
    expect(
      title(
        'FILLING OF A VACANCY IN THE OFFICE OF MEMBER OF THE MANMUNAI WEST '
        '(VAVUNATHEEVU) PRADESHIYA SABHA UNDER SECTION 66A(1)(b) OF THE LOCAL '
        'AUTHORITIES ELECTIONS ORDINANCE (CHAPTER 262)',
      ),
      'New member, Manmunai West Pradeshiya Sabha',
    );
  });

  test('the PDF spells the council right, the list says how many', () {
    const pdf =
        'FILLING OF A VACANCY IN THE OFFICE OF MEMBER OF THE VALIKAMAM SOUTH '
        'PRADESHIYA SABHA UNDER SECTION 66A(1)(b) OF THE LOCAL AUTHORITIES '
        'ELECTIONS ORDINANCE (CHAPTER 262)';

    expect(
      title(
        'Elections Commission - Filling of a Vacancy in the Office of Member '
        'of the Valikama South P.S Filling of a vacancy in the Office of '
        'memeber of the Polpithigana P.S',
        pdf: pdf,
      ),
      'New members, Valikamam South Pradeshiya Sabha and 1 more',
    );
    expect(
      title(
        'Election Commission - Filling of a Vacancy in the 02 Members of '
        'Gampaha P.S',
        issuer: 'Election Commission',
      ),
      'New members, Gampaha Pradeshiya Sabha',
    );
  });

  test('a seat lost, and one filled in the same gazette', () {
    const official =
        'NOTICE UNDER SECTION 10A(1)(a) OF THE LOCAL AUTHORITIES ELECTIONS '
        'ORDINANCE (CHAPTER 262) Talawakelle - Lindula Urban Council';

    expect(
      title(
        official,
        pdf: official,
        issuer:
            'Election Commission- Notice Under Section 10A (1) (a) '
            'Thalawakelle, Lindula U/C. Filling of a Vacancy in the office of '
            'member of the Chavakachcheri U/C',
      ),
      'Seat vacated, Talawakelle - Lindula Urban Council',
    );
  });

  test('chairmen and mayors', () {
    expect(
      title(
        'Elections Commission - Filling the vacancy in the Office of Deputy '
        'Mayor of the Negombo Municipal Council',
      ),
      'New deputy mayor, Negombo Municipal Council',
    );
    expect(
      title(
        'Elections Commission - Appointments Accordance with the Provisions '
        'of 66 C (4) L.A.E.O Post of Chairman and Vice Chairman of Anamaduwa '
        'P S',
      ),
      'New chairman and vice chairman, Anamaduwa Pradeshiya Sabha',
    );
    // 66(G) is a vacancy, or a meeting to fill one.
    expect(
      title(
        'TO FILLING THE VACANCIES IN THE POST OF VICE CHAIRMAN OF THE KINNIYA '
        'URBAN COUNCIL AND ADDALACHCHENAI PRADESHIYA SABHA UNDER SECTION '
        '66(G) OF THE LOCAL AUTHORITIES ELECTIONS ORDINANCE (CHAPTER 262)',
      ),
      'Vice chairman vacancy, Kinniya Urban Council and 1 more',
    );
  });

  test('Parliament and the registers', () {
    expect(
      title('Elections Commission - Revision of Electoral Registers - 2026'),
      'Revision of electoral registers',
    );
    expect(
      title(
        'Elections Commission - Order under Article 98 (8) of the '
        'Constitution Revision or Electoral Registers for the year 2026',
      ),
      'Number of MPs for each district',
    );
    expect(
      title(
        'Election Commission - Filling of a Vacancy under Paragraph 13 (B)',
        issuer: 'Election Commission',
        pdf:
            'FILLING OF A VACANCY UNDER PARAGRAPH 13(B) OF ARTICLE 99 OF THE '
            'CONSTITUTION OF THE DEMOCRATIC SOCIALIST REPUBLIC OF SRI LANKA',
      ),
      'Vacancy in Parliament filled',
    );
    expect(
      title(
        'Elections Commission - Order Under sub Section 8 (9)\n'
        'Parliamentary Elections Act No 10 of 1981',
      ),
      'Recognised political parties',
    );
  });

  test('an election being called is news, and stays whole', () {
    for (final headline in [
      'Notice of Nominations for the Local Authorities Elections, 2029',
      'Provincial Councils Elections Act No 2 of 1988 - Notice',
      'Postponement of the Poll, Kalmunai Municipal Council',
      'Notice to Recognised Political Parties on Nominations',
    ]) {
      expect(callsElection(election(headline)), isTrue, reason: headline);
      expect(title(headline), headline);
    }

    expect(
      callsElection(
        election(
          'Elections Commission - Filling of a Vacancy in the Office of '
          'member of the Mannar U/C',
        ),
      ),
      isFalse,
    );
  });

  test('one that names no council says only what it is under', () {
    expect(
      title(
        'LOCAL AUTHORITIES ELECTIONS ORDINANCE (CHAPTER 262) Notice under '
        'Section 66g',
      ),
      'Local council notice',
    );
    // Nothing known about it: the official title.
    expect(title('NOTICE TO VOTERS ABROAD'), 'Notice to Voters Abroad');
  });
}
