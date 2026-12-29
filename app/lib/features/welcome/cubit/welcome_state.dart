part of 'welcome_cubit.dart';

final class WelcomeState extends Equatable {
  const WelcomeState({
    this.loaded = false,
    this.following = const {...Interest.values},
    this.district = defaultGasDistrict,
  });

  /// Whether what is followed now is known.
  final bool loaded;
  final Set<Interest> following;

  /// Where gas is priced.
  final String district;

  WelcomeState copyWith({Set<Interest>? following, String? district}) =>
      WelcomeState(
        loaded: loaded,
        following: following ?? this.following,
        district: district ?? this.district,
      );

  @override
  List<Object?> get props => [loaded, following, district];
}
