import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/format/titles/plain_words.dart';

void main() {
  test('marks and ligatures read as the letters a keyboard has', () {
    final printed = [
      'Certi',
      String.fromCharCode(0xFB01),
      'cate ',
      String.fromCharCode(0x2013),
      ' Registrar General',
      String.fromCharCode(0x2019),
      's',
    ].join();

    expect(plainWords(printed), "Certificate - Registrar General's");
  });

  test('stray spaces and line breaks go', () {
    expect(
      plainWords('Customs Ordinance ( Chapter 235 )\nOrder , under  Section 2'),
      'Customs Ordinance (Chapter 235) Order, under Section 2',
    );
  });

  test("the lists' misspellings are mended, in the case they are in", () {
    expect(
      plainWords('Special Commodity leavy Act'),
      'Special Commodity levy Act',
    );
    expect(plainWords('Minsitry of Labour'), 'Ministry of Labour');
    expect(
      plainWords('SRL LANKA ELECTRICITY ACT'),
      'SRI LANKA ELECTRICITY ACT',
    );
    expect(plainWords('Bank of S/L'), 'Bank of Sri Lanka');
    // Only whole words.
    expect(plainWords('interleavy'), 'interleavy');
  });

  test('a sentence starts with a capital', () {
    expect(capitalised('open exam'), 'Open exam');
    expect(capitalised(''), '');
  });
}
