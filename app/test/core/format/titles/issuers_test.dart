import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/titles/issuers.dart';

void main() {
  test('an office has one name, however the list writes it', () {
    for (final written in [
      'Elections Commission',
      'Election commission',
      'Commission of Elections',
      'Elections Commision',
      'Election Commotion',
      // The notice's title, run on after the name.
      'Election Commission -Filling of a Vacancy in the Office of member of '
          'the Mirigama P.S',
    ]) {
      expect(issuerName(written), 'Election Commission', reason: written);
    }
    for (final written in [
      'M/of Labour',
      'M/ of Labour',
      'Minstry of Labour',
    ]) {
      expect(issuerName(written), 'Ministry of Labour', reason: written);
    }
    expect(issuerName('Labour Departmnet'), 'Department of Labour');
    expect(issuerName('Ministry 0f Energy'), 'Ministry of Energy');
    expect(issuerName('Central Bank of S/L'), 'Central Bank of Sri Lanka');
    expect(
      issuerName('De. of Census and Statistics'),
      'Department of Census and Statistics',
    );
  });

  test('a department named after its ministry is who publishes', () {
    expect(
      issuerName(
        'Ministry of Justice and National Integration Department of '
        'Prisons',
      ),
      'Department of Prisons',
    );
  });

  test('a title the list runs on after the office is kept', () {
    expect(
      listedAs('Election Commission- Appointed A. B. Silva for Moratuwa M.C'),
      'Election Commission- Appointed A. B. Silva for Moratuwa M.C',
    );
    expect(listedAs('Commission of Elections'), isNull);
    expect(listedAs('Ministry of Labour'), isNull);
    expect(listedAs(null), isNull);
  });

  test('nobody is nobody', () {
    expect(issuerName(null), isNull);
    expect(issuerName('Examination Notice'), isNull);
    expect(shortIssuer(null), isNull);
  });

  test('a row has room for the short name', () {
    expect(shortIssuer('Central Bank of Sri Lanka'), 'Central Bank');
    expect(shortIssuer('Sri Lanka Railway'), 'Railway Department');
    expect(
      shortIssuer(
        'Commission to Investigate Allegations of Bribery or Corruption',
      ),
      'Bribery Commission',
    );
    // A long ministry goes by the first of its subjects.
    expect(
      shortIssuer(
        'Ministry of Public Administration, Provincial Councils and Local '
        'Government',
      ),
      'Ministry of Public Administration',
    );
    expect(
      shortIssuer('Department of Fisheries and Aquatic Resources'),
      'Fisheries Department',
    );
    // One that fits stays whole.
    expect(
      shortIssuer('Ministry of Health & Mass Media'),
      'Ministry of Health and Mass Media',
    );
  });
}
