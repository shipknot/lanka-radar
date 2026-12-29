import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/titles/labour.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

import 'titled.dart';

CardLines lines(String headline, {String? pdf, String? issuer}) => labourLines(
  titled(
    headline,
    issuer: issuer ?? 'Ministry of Labour',
    pdf: pdf,
    number: '2512/32',
  ),
);

/// A made-up name between two employers.
const someone = 'A.B. Perera';

void main() {
  test('a wages board by its trade', () {
    expect(
      lines(
        'WAGES BOARDS ORDINANCE Notification WAGES BOARD FOR THE BRICK AND '
        'TILE MANUFACTURING TRADE',
      ),
      (
        title: 'Wages board for the brick and tile manufacturing trade',
        detail: 'Ministry of Labour',
      ),
    );
  });

  test('the list may name only the act, and the PDF the trade', () {
    expect(
      lines(
        'Department of Labour - Wages Boards Ordinance',
        issuer: 'Department of Labour',
        pdf:
            'WAGES BOARDS ORDINANCE Notification WAGES BOARD FOR THE HOTEL AND '
            'CATERING TRADE',
      ).title,
      'Wages board for the hotel and catering trade',
    );
  });

  test('a wages board that goes says so', () {
    expect(
      lines('ABOLITION OF THE WAGES BOARD FOR THE MATCH TRADE').title,
      'Abolition of the Wages Board for the Match Trade',
    );
  });

  test('the monthly allowance by its crops', () {
    expect(
      lines(
        'SPECIAL ALLOWANCE PAYABLE TO WORKERS IN THE COCOA, CARDAMOM AND '
        'PEPPER GROWING AND MANUFACTURING TRADE',
      ).title,
      'Allowance for cocoa, cardamom and pepper workers',
    );
  });

  test('a dispute by the employer, and what was done with it', () {
    expect(
      lines(
        'Ministry of Labour - Industrial Dispute between $someone and Lanka '
        'Sugar Company (Pvt) Ltd',
        pdf:
            'THE INDUSTRIAL DISPUTES ACT, CHAPTER 131 OF THE LEGISLATIVE '
            'ENACTMENTS OF CEYLON (1956 REVISED EDITION) Order under Section '
            '4(1)',
      ),
      (
        title: 'Labour dispute at Lanka Sugar Company (Pvt) Ltd',
        detail: 'Sent to arbitration, Ministry of Labour',
      ),
    );
    expect(
      lines(
        'Ministry of Labour - Industrial Dispute between\n'
        '1) $someone and Mahaweli Authority of Sri Lanka\n'
        '2) $someone and Lanka Salt Limited',
        pdf:
            'THE INDUSTRIAL DISPUTES ACT, CHAPTER 131 OF THE LEGISLATIVE '
            'ENACTMENTS OF CEYLON (1956 REVISED EDITION) Revocation of Order '
            'under Section 4(1)',
      ),
      (
        title: 'Disputes at Mahaweli Authority of Sri Lanka and 1 more',
        detail: 'Arbitration cancelled, Ministry of Labour',
      ),
    );
  });

  test('a union on one side is never the employer', () {
    expect(
      lines(
        'Ministry of Labour - Industrial Dispute between Inter Company '
        'Employees Union and Elpitiya Plantations PLC',
      ).title,
      'Labour dispute at Elpitiya Plantations PLC',
    );
  });

  test('people are never named', () {
    expect(
      lines(
        'Ministry of Labour - Industrial Dispute between $someone and '
        'C. D. Silva',
      ),
      (title: 'Labour dispute', detail: 'Ministry of Labour, gazette 2512/32'),
    );
  });

  test('one that names nobody by its section and gazette', () {
    expect(
      lines(
        'THE INDUSTRIAL DISPUTES ACT, CHAPTER 131 OF THE LEGISLATIVE '
        'ENACTMENTS OF CEYLON (1956 REVISED EDITION) Order under Section 4(1)',
      ),
      (
        title: 'Labour dispute sent to arbitration',
        detail: 'Ministry of Labour, gazette 2512/32',
      ),
    );
    expect(
      lines(
        'THE INDUSTRIAL DISPUTES ACT, CHAPTER 131 OF THE LEGISLATIVE '
        'ENACTMENTS OF CEYLON (1956 REVISED EDITION) Revocation of Order under '
        'Section 4(1)',
      ).title,
      'Arbitration of a labour dispute cancelled',
    );
    // An award or an agreement: the title doesn't say which.
    expect(
      lines('THE INDUSTRIAL DISPUTES ACT, CHAPTER 131').title,
      'Industrial Disputes Act notice',
    );
  });

  test('a collective agreement', () {
    expect(lines('Ministry of Labour - Collective Agreement'), (
      title: 'Collective agreement',
      detail: 'Ministry of Labour, gazette 2512/32',
    ));
  });
}
