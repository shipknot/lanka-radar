import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/titles/orders.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

import 'titled.dart';

const trade = 'Department of Trade and Investment Policy';
const finance = 'Department of Fiscal Policy';
const bank = 'Central Bank of Sri Lanka';
const utilities = 'Public Utilities Commission of Sri Lanka';
const consumer = 'Consumer Affairs Authority';
const imports = 'Imports and Exports Control Department';

CardLines lines(String headline, {required String issuer, String? pdf}) =>
    orderLines(titled(headline, issuer: issuer, pdf: pdf, number: '2517/59'));

String title(String headline, {required String issuer, String? pdf}) =>
    lines(headline, issuer: issuer, pdf: pdf).title;

void main() {
  test('a tax by its name, whatever the section', () {
    expect(
      lines(
        '$trade - Special Commodity leavy Act No 48 of 2007',
        issuer: trade,
        pdf: 'SPECIAL COMMODITY LEVY ACT, No. 48 OF 2007 Order under Section 2',
      ),
      (title: 'Special commodity levy', detail: trade),
    );
    expect(
      title(
        '$finance - Order made Under Section 03 of the Excise ( Special '
        'Provisions) Act No 13 of 1989',
        issuer: finance,
      ),
      'Excise duty',
    );
    expect(
      title(
        'Department of Inland Revenue - Value Added Tax Act No . 14 of 2002',
        issuer: 'Department of Inland Revenue',
      ),
      'Value added tax',
    );
    expect(
      title(
        '$trade - Sri Lanka Export Development Act No , 40 of 1979',
        issuer: trade,
      ),
      'Cess levy',
    );
  });

  test('customs orders by what they set', () {
    expect(
      title(
        '$trade - The Customs Ordinance (Chapter 235) Order under Section 10A',
        issuer: trade,
      ),
      'Surcharge on customs import duty',
    );
    // The PDF's title may have the section where the list doesn't.
    expect(
      title(
        '$trade - Customs Ordinance ( Chapter 235) Order Under Section 10',
        issuer: trade,
        pdf:
            'CUSTOMS NOTIFICATION Customs Ordinance (Chapter 235) ORDER UNDER '
            'SECTION 10 A',
      ),
      'Surcharge on customs import duty',
    );
    expect(
      title('$trade - Revenue Protection Order No.01/2026', issuer: trade),
      'Customs import duty rates',
    );
    expect(
      title(
        '$trade - Regulations Under Section 101 ( chapter 235) of the Customs '
        'Ordinance',
        issuer: trade,
      ),
      'Customs regulations',
    );
    expect(
      title(
        '$trade - The Custom ordinance Order Under Section 19 A',
        issuer: trade,
      ),
      'Customs order',
    );
  });

  test('import and export regulations by their number', () {
    expect(
      title(
        '$imports - Imports and Exports (Control) Regulations No, 02 of 2026',
        issuer: imports,
        pdf: 'IMPORTS AND EXPORTS (CONTROL) ACT, No. 1 OF 1969',
      ),
      'Import and export regulations No. 2 of 2026',
    );
    expect(
      title(
        '$imports - Imports and Exports (Control) Act, 01 of 1969',
        issuer: imports,
      ),
      'Import and export regulations',
    );
    // This one has its subject in the issuer's place.
    expect(
      title(
        'IMPORTS AND EXPORTS (CONTROL) ACT, No. 1 OF 1969',
        issuer:
            'Imports and Exports (Control) Regulations on Prohibition of '
            'Importation of Goods No-07 of 2026',
      ),
      'Prohibition of importation of goods',
    );
  });

  test('the price index by its month, when the title has one', () {
    const office = 'Department of Census and Statistics';
    const pdf =
        'NATIONAL CONSUMER PRICE INDEX COMPUTED BY THE DEPARTMENT OF CENSUS '
        'AND STATISTICS (Base : 2021 = 100)';

    expect(
      title(
        '$office - National Consumer Price Index - September 2026',
        issuer: office,
        pdf: pdf,
      ),
      'National consumer price index, September 2026',
    );
    expect(
      title(pdf, issuer: office, pdf: pdf),
      'National consumer price index',
    );
  });

  test('a finance company by its name', () {
    expect(
      title(
        '$bank - Concellation of the Licence of Associated Motor Finance '
        'Company P.L.C',
        issuer: bank,
        pdf: 'Notification',
      ),
      'Associated Motor Finance Company PLC licence cancelled',
    );
    expect(
      title(
        '$bank - Extension of the Term of the Administrator Appointed to '
        'Nation Lanka PLC',
        issuer: bank,
        pdf:
            'EXTENSION OF THE TERM OF THE ADMINISTRATOR APPOINTED TO NATION '
            'LANKA FINANCE PLC UNDER SECTION 18 OF THE BANKING ACT',
      ),
      "Administrator's term extended, Nation Lanka Finance PLC",
    );
  });

  test('a direction to traders', () {
    expect(
      title(
        'CONSUMER AFFAIRS AUTHORITY ACT, No. 9 OF 2003 (Amended) Direction '
        'under Section 12 (2)',
        issuer: consumer,
      ),
      'Direction to manufacturers and traders',
    );
    expect(
      title(
        '$consumer - Consumer Affairs Authority Act No 09 of 2003 Direction '
        'No 98',
        issuer: consumer,
      ),
      'Direction No. 98 to manufacturers and traders',
    );
  });

  test('regulations with a subject in brackets go by it', () {
    expect(
      title(
        '$trade - Foreign Exchange ( Found Transfers Abroad by Emigrants) '
        'Regulations No 02 of 2026',
        issuer: trade,
        pdf: 'FOREIGN EXCHANGE ACT, No. 12 OF 2017',
      ),
      'Foreign exchange: fund transfers abroad by emigrants',
    );
  });

  test('a subject after the act is the title', () {
    expect(
      title(
        '$bank - Central Bank of Sri Lanka Act, No. 16 of 2023 Rules on the '
        'Collection of Statistics and Information',
        issuer: bank,
        pdf: 'CENTRAL BANK OF SRI LANKA ACT, No. 16 OF 2023',
      ),
      'Rules on the Collection of Statistics and Information',
    );
    expect(
      title(
        '$bank - Rules on Reserve Requirement No. 01 of 2026',
        issuer: bank,
      ),
      'Rules on Reserve Requirement',
    );
    expect(
      title(
        'PUBLIC UTILITIES COMMISSION OF SRI LANKA Publishing of Revised '
        'Expenditure Budget - 2026',
        issuer: 'Public Utilities Commission',
      ),
      'Revised Expenditure Budget 2026',
    );
    expect(
      title(
        '$utilities - The Sri Lanka Electricity Act, No. 20 of 2009 (Amended) '
        'Issuance of Certificate of Exemption Harbour Village (Pvt) Ltd and '
        '02 other Companies',
        issuer: utilities,
      ),
      'Certificate of exemption, Harbour Village (Pvt) Ltd and 2 more',
    );
  });

  test('an act alone stays the act, with the gazette to tell it apart', () {
    expect(
      lines(
        '$utilities - Sri Lanka Electricity Act, No. 36 of 2024',
        issuer: utilities,
        pdf:
            'SRI LANKA ELECTRICITY ACT, No. 36 OF 2024 Order under Sub section '
            '(1) of the Section 28',
      ),
      (
        title: 'Electricity Act order',
        detail: 'Public Utilities Commission, gazette 2517/59',
      ),
    );
    // The PDF has the right act; the drafters' file number goes.
    expect(
      title(
        'Ministry of Energy - Regulation under the Sri Lanka Election Act 36 '
        'of 2024',
        issuer: 'Ministry of Energy',
        pdf: 'L.D.-B 5/2025 SRL LANKA ELECTRICITY ACT, No. 36 OF 2024',
      ),
      'Electricity Act regulation',
    );
    expect(
      title(
        '$bank - $bank Act, No 16 of 2023',
        issuer: bank,
        pdf: 'CENTRAL BANK OF SRI LANKA ACT, No. 16 OF 2023',
      ),
      'Central Bank Act notice',
    );
    expect(
      title(
        'Betting and Gaming Levy Act No 40 of 1988 - Notice under Section 2',
        issuer: finance,
      ),
      'Betting and Gaming Levy Act notice',
    );
  });

  test('no act either: the office and its kind', () {
    expect(
      lines(
        '$utilities - Direction Issued under Section 18 (9) (a) of $utilities '
        '(E Only)',
        issuer: utilities,
        pdf: 'PUBLIC UTILITIES COMMISSION OF SRI LANKA',
      ),
      (
        title: 'Public Utilities Commission direction',
        detail: 'Gazette 2517/59',
      ),
    );
  });
}
