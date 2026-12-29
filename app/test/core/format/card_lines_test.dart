import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/core/format/headlines.dart';

import '../../helpers/fake_branch.dart';
import 'titles/titled.dart';

FeedItem order(List<KeyNumber> numbers) => FeedItem(
  id: 'x',
  source: 'gazettes',
  topic: 'prices',
  headlineEn: 'Consumer Affairs Authority Act, No. 9 of 2003',
  issuer: 'Consumer Affairs Authority',
  keyNumbers: numbers,
  published: DateTime(2026, 9, 4),
);

KeyNumber price(String label, double value, [double? previous]) =>
    KeyNumber(label: label, value: value, unit: 'LKR', previous: previous);

void main() {
  group('a price order says what changed', () {
    test('a price that was set, or moved', () {
      expect(
        cardTitle(order([price('Tuna 155g', 220)])),
        'Tuna 155g fixed at Rs 220',
      );
      expect(
        cardTitle(order([price('Lanka Petrol 92 Octane', 399, 414)])),
        'Petrol 92 down to Rs 399',
      );
      expect(
        priceChange(price('Lanka Auto Diesel', 407, 392)),
        'Diesel up to Rs 407',
      );
      expect(priceChange(price('Rice', 220, 220)), 'Rice stays at Rs 220');
    });

    test('with how many more prices it sets, and who set them', () {
      final item = order([
        price('Tuna 155g', 220),
        price('Tuna 425g', 510),
        price('Mackerel 425g', 480),
      ]);

      expect(cardTitle(item), 'Tuna 155g fixed at Rs 220, and 2 more');
      expect(cardDetail(item), 'Consumer Affairs Authority');
    });

    test('sizes without a name go by their range', () {
      expect(
        cardTitle(
          order([
            price('500ml - 999 ml', 80),
            price('1 litre - 1.499 litre', 120),
            price('5 litre - 6.999 litre', 400),
          ]),
        ),
        'Maximum prices, 500 ml to 5 litres',
      );
    });
  });

  group('a gas list', () {
    // Laugfs's lists carry the prices before; the first company in a title is
    // whose list it is.
    FeedItem laugfs({
      required double colombo,
      required Map<String, Object?> before,
    }) => FeedItem(
      id: 'gas-laugfs-2026-11-18',
      source: 'laugfs',
      topic: 'prices',
      headlineEn: 'Laugfs gas prices from 18 Nov 2026',
      issuer: 'Laugfs Gas',
      keyNumbers: [price('12.5 kg', 4765, colombo)],
      published: DateTime(2026, 11, 18),
      data: {
        'sizes': const ['12.5 kg'],
        'districts': const {
          'Colombo': [4765],
          'Jaffna': [5136],
          'Kandy': [4980],
        },
        'before': before,
      },
    );

    test('says how the price moved in Colombo', () {
      final item = laugfs(colombo: 4965, before: const {});

      expect(cardTitle(item), 'Laugfs gas prices changed');
      expect(cardDetail(item), '12.5 kg down to Rs 4,765 in Colombo');
    });

    test('or in how many other districts it did', () {
      final item = laugfs(
        colombo: 4765,
        before: const {
          'Colombo': [4765],
          'Jaffna': [5336],
          'Kandy': [5100],
        },
      );

      expect(cardTitle(item), 'Laugfs gas prices changed');
      expect(cardDetail(item), '2 districts, Colombo stays the same');
    });

    test('never says more than its data does', () {
      // The first list there is: nothing to compare with.
      final first = FeedItem.fromJson(
        gasList('2026-10-06', {
          'Colombo': [4365, 1750, 815],
        }),
      );
      expect(cardTitle(first), 'Litro gas prices from 6 October');
      expect(cardDetail(first), '12.5 kg is Rs 4,365 in Colombo');

      // The same in Colombo, and no word of the other districts.
      final same = laugfs(colombo: 4765, before: const {});
      expect(cardTitle(same), 'Laugfs gas prices from 18 November');
      expect(cardDetail(same), 'Colombo stays the same');
    });
  });

  group('a notice of the Department of Examinations', () {
    CardLinesOf exam(
      String headline, {
      Map<String, Object?> data = const {'kind': 'school'},
      Map<String, String> links = const {},
    }) => CardLinesOf(
      titled(
        headline,
        topic: 'exams',
        issuer: 'Department of Examinations',
        data: data,
        links: links,
      ),
    );

    test('a timetable goes by its exam, and says when it changed', () {
      expect(
        exam(
          'General Certificate of Education (Ordinary Level) Examination - '
          '2026 Time Table',
          data: const {'kind': 'timetable'},
        ).title,
        'O/L 2026 timetable',
      );
      expect(
        exam(
          'General Certificate of Education (Advanced Level) Examination - '
          '2026 (Amended)',
          data: const {'kind': 'school', 'days': <Object?>[]},
        ).title,
        'A/L 2026 timetable changed',
      );
    });

    test('results, and one notice about two exams', () {
      expect(
        exam(
          'MEDIA NOTICE G.C.E. (A/L) EXAMINATION - 2025 Re-scrutiny of Results '
          'Calling Applications for Re-scrutiny of Results',
        ).title,
        'A/L 2025 results re-scrutiny',
      );
      expect(
        exam(
          'General Certificate of Education (Advanced Level) Examination - '
          '2025/General Information Technology Examination - 2025',
        ).title,
        'A/L 2025 and GIT 2025 exams',
      );
    });

    test('says it all when it is about more than the exam itself', () {
      for (final headline in [
        'Postponement of the G.C.E. (Advanced Level) Examination - 2026',
        'Release of Results of the G.C.E. (O/L) Examination - 2026',
        'G.C.E. (A/L) Examination - 2026 (Postponed Subjects) Time Table',
      ]) {
        expect(
          exam(headline, data: const {'kind': 'timetable'}).title,
          headline,
        );
      }
      expect(
        exam('Grade 5 Scholarship Examination - 2027').title,
        'Grade 5 Scholarship 2027 exam',
      );
    });

    test('one titled only "Press Release" says in what languages it is', () {
      final release = exam(
        'Press Release - 2025.12.10',
        data: const {'kind': 'notice'},
        links: const {'pdf_si': 'si', 'pdf_ta': 'ta'},
      );

      expect(release.title, 'Press release');
      expect(
        release.detail,
        'Department of Examinations, in Sinhala and Tamil',
      );
    });
  });

  test('a gazette the list gives no title goes by its number', () {
    final item = titled(
      'Ministry of Labour',
      issuer: 'Ministry of Labour',
      number: '2516/09',
      data: const {'group': 'labour'},
      links: const {'pdf_si': 'si'},
    );

    expect(cardTitle(item), 'Gazette 2516/09');
    expect(cardDetail(item), 'Ministry of Labour, in Sinhala');
  });

  test("the dollar's move goes by its everyday name", () {
    final item = titled(
      'USD/LKR up 2.2% in a week, to 336.39',
      topic: 'rates',
      issuer: 'Central Bank of Sri Lanka',
    );

    expect(cardTitle(item), 'Dollar up 2.2% in a week, to Rs 336.39');
    expect(cardDetail(item), 'Central Bank');
  });

  test("a notification's meta line has the topic, and who it is from", () {
    expect(
      itemMeta(
        titled(
          'Post of Registrar of Marriages',
          topic: 'jobs',
          issuer: 'Registrar General',
        ),
      ),
      "Jobs${dot}Registrar General's Department",
    );
    // A gas list's own line says a price, which is the notification's body.
    expect(
      itemMeta(
        FeedItem.fromJson(
          gasList('2026-10-06', {
            'Colombo': [4365, 1750, 815],
          }),
        ),
      ),
      'Prices${dot}Litro Gas Lanka',
    );
  });

  test('school exams by their short names', () {
    expect(shortExam('Grade 5 Scholarship Examination'), 'Grade 5 Scholarship');
    expect(shortExam('G.C.E. (O/L) Examination 2026'), 'O/L 2026');
    expect(shortExam('Press Release'), isNull);
  });
}

/// What a row says about [item].
extension type CardLinesOf(FeedItem item) {
  String get title => cardTitle(item);
  String? get detail => cardDetail(item);
}
