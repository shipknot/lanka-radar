import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/health.dart';
import 'package:lanka_radar/core/format/source_notes.dart';

void main() {
  final now = DateTime(2026, 12, 28, 9);

  SourceHealth source(
    String name, {
    DateTime? success,
    String? error,
    bool paused = false,
  }) => SourceHealth(
    name: name,
    source: name,
    lastRun: now,
    lastSuccess: success,
    lastError: error,
    onPhone: true,
    paused: paused,
  );

  String? note(List<SourceHealth> phone) => sourceNote(
    Health(phone: phone),
    'harti',
    who: 'HARTI',
    now: now,
  );

  final down = source(
    'harti',
    success: DateTime(2026, 12, 25, 15),
    error: 'certificate expired',
  );

  test('a site that stopped answering says since when', () {
    expect(
      note([source('cbsl', success: now), down]),
      "HARTI's website hasn't answered since 25 December. "
      'These are its last prices.',
    );
  });

  test('a phone that was offline is not the site being down', () {
    final offline = source(
      'cbsl',
      success: DateTime(2026, 12, 25, 15),
      error: 'offline',
    );
    expect(note([offline, down]), isNull);
  });

  test('a miss or two are nothing to speak of', () {
    expect(
      note([
        source('cbsl', success: now),
        source('harti', success: DateTime(2026, 12, 27), error: 'timeout'),
      ]),
      isNull,
    );
    expect(note([source('harti', success: now)]), isNull);
    expect(note([source('harti', error: 'never reached')]), isNull);
    expect(note(const []), isNull);
    expect(sourceNote(null, 'harti', who: 'HARTI', now: now), isNull);
  });

  test('a paused source says so', () {
    expect(
      note([source('harti', success: now, paused: true)]),
      'HARTI is paused for now. These are its last prices.',
    );
  });
}
