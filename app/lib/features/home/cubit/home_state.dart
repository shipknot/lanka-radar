part of 'home_cubit.dart';

final class HomeState extends Equatable {
  const HomeState({
    this.items,
    this.refreshing = false,
    this.failed = false,
    this.notices = NoticeFilter.forYou,
    this.newSince,
    this.nowCard,
    this.health,
    this.gasDistrict = defaultGasDistrict,
    this.wholesaleCentre = defaultWholesaleCentre,
    this.foodMarket = defaultFoodMarket,
    this.picked,
  });

  /// How far back a new item may have been published: history filling in is
  /// never marked new.
  static const newWithin = Duration(days: 14);

  /// Null until the database first answers.
  final List<FeedItem>? items;
  final bool refreshing;

  /// The last refresh failed.
  final bool failed;

  /// What Notices lists.
  final NoticeFilter notices;

  /// When the feed was last left: items that arrived after it are new. Null on a
  /// fresh install, when nothing is marked.
  final DateTime? newSince;

  /// The Now card's values; null until first loaded.
  final NowData? nowCard;

  /// Every source's health, for the app bar's warning.
  final Health? health;

  /// The district whose LP gas prices Prices shows.
  final String gasDistrict;

  /// The economic centre whose wholesale vegetable prices Prices shows.
  final String wholesaleCentre;

  /// The market whose food prices Prices shows.
  final String foodMarket;

  /// The feed's topics picked to follow; null for all of them.
  final Set<String>? picked;

  /// Whether [topic] is among the topics picked.
  bool follows(String topic) => picked?.contains(topic) ?? true;

  /// The items of the topics picked.
  List<FeedItem>? get forYou => picked == null
      ? items
      : [
          for (final item in items ?? const <FeedItem>[])
            if (follows(item.topic)) item,
        ];

  /// The items Notices lists.
  List<FeedItem>? get visibleItems => notices == NoticeFilter.forYou
      ? forYou
      : [
          for (final item in items ?? const <FeedItem>[])
            if (notices.lists(item.topic)) item,
        ];

  bool isNew(FeedItem item) {
    final since = newSince;
    final seen = item.firstSeen;
    return since != null &&
        seen != null &&
        seen.isAfter(since) &&
        item.published.isAfter(since.subtract(newWithin));
  }

  HomeState copyWith({
    List<FeedItem>? items,
    bool? refreshing,
    bool? failed,
    NoticeFilter? notices,
    DateTime? Function()? newSince,
    NowData? nowCard,
    Health? health,
    String? gasDistrict,
    String? wholesaleCentre,
    String? foodMarket,
    Set<String>? Function()? picked,
  }) => HomeState(
    items: items ?? this.items,
    refreshing: refreshing ?? this.refreshing,
    failed: failed ?? this.failed,
    notices: notices ?? this.notices,
    newSince: newSince != null ? newSince() : this.newSince,
    nowCard: nowCard ?? this.nowCard,
    health: health ?? this.health,
    gasDistrict: gasDistrict ?? this.gasDistrict,
    wholesaleCentre: wholesaleCentre ?? this.wholesaleCentre,
    foodMarket: foodMarket ?? this.foodMarket,
    picked: picked != null ? picked() : this.picked,
  );

  @override
  List<Object?> get props => [
    items,
    refreshing,
    failed,
    notices,
    newSince,
    nowCard,
    health,
    gasDistrict,
    wholesaleCentre,
    foodMarket,
    picked,
  ];
}
