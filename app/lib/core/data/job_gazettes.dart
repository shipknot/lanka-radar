import 'dart:convert';

import 'package:equatable/equatable.dart';

/// The last weeks' job gazettes, kept by the workflow.
const jobGazettesPath = 'datasets/weekly-gazettes.json';

/// A Friday's gazette of vacancies and examinations. The Sinhala one comes out
/// first; its notices are read once the English one is there.
final class JobGazette extends Equatable {
  const JobGazette({required this.week, this.links = const {}});

  /// The gazette's date.
  final DateTime week;

  /// pdf_si, pdf_ta and pdf_en, those that are out.
  final Map<String, String> links;

  bool get inEnglish => links.containsKey('pdf_en');

  /// When the first of them was put up, days after the gazette's date: their
  /// file names end in the time, in Unix seconds.
  DateTime get out {
    final times = [
      for (final link in links.values)
        if (_putUp.firstMatch(link)?[1] case final seconds?)
          int.parse(seconds) * 1000,
    ]..sort();
    return times.isEmpty
        ? week
        : DateTime.fromMillisecondsSinceEpoch(times.first);
  }

  static final _putUp = RegExp(r'_(\d{10})\.pdf$', caseSensitive: false);

  @override
  List<Object?> get props => [week, links];
}

/// The gazettes in the workflow's `datasets/weekly-gazettes.json`, newest
/// first.
List<JobGazette> jobGazettesFrom(String? body) {
  if (body == null) {
    return const [];
  }
  final json = jsonDecode(body) as Map<String, Object?>;
  return [
    for (final entry in json['gazettes'] as List<Object?>? ?? const [])
      if (entry case {
        'week': final String week,
        'links': final Map<String, Object?> links,
      })
        JobGazette(
          week: DateTime.parse(week),
          links: {
            for (final MapEntry(:key, :value) in links.entries)
              if (value is String) key: value,
          },
        ),
  ]..sort((a, b) => b.week.compareTo(a.week));
}
