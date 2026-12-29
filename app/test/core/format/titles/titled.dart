import 'package:lanka_radar/core/data/feed_item.dart';

/// A notice as the lists have it: the English title, who published it, and
/// for a gazette its number and the title on its PDF.
FeedItem titled(
  String headline, {
  String topic = 'gazettes',
  String? issuer,
  String? tamil,
  String? pdf,
  String? number,
  Map<String, Object?> data = const {},
  Map<String, String> links = const {},
}) => FeedItem(
  id: 'x',
  source: topic,
  topic: topic,
  issuer: issuer,
  headlineEn: headline,
  headlineTa: tamil,
  published: DateTime(2026, 10, 12),
  links: links,
  data: {'title': ?pdf, 'number': ?number, ...data},
);
