import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/data/power_log.dart';

/// How the last look for power cuts went.
enum PowerCheck { idle, checking, done, failed }

final class PowerState extends Equatable {
  const PowerState({
    required this.now,
    this.setup,
    this.power,
    this.check = PowerCheck.idle,
    this.looked,
    this.finding = false,
    this.picked,
    this.around = const {},
    this.readingAround = false,
    this.logs = const {},
  });

  /// The minute shown.
  final DateTime now;

  /// Null until read.
  final PowerSetup? setup;

  /// The cuts at each place as last read.
  final PowerNow? power;
  final PowerCheck check;

  /// When the last look began.
  final DateTime? looked;

  /// Places' load shedding groups are being looked up.
  final bool finding;

  /// The ID of the place picked to be shown.
  final String? picked;

  /// The cuts around each place shown so far, by its ID.
  final Map<String, PowerAround> around;

  /// The areas around the place shown are being read.
  final bool readingAround;

  /// The cuts each place has had, by its ID.
  final Map<String, PowerLog> logs;

  /// The place on screen: the one picked, else the first.
  Place? get shown {
    final places = setup?.places ?? const [];
    return places.where((place) => place.id == picked).firstOrNull ??
        places.firstOrNull;
  }

  /// How [place] stands; null while it isn't set up.
  PlaceCuts? cutsAt(Place place) =>
      power?.places.where((cuts) => cuts.place.id == place.id).firstOrNull;

  /// EDLCare doesn't answer: the last look began after [cuts] was read.
  bool failedFor(PlaceCuts? cuts) {
    final read = cuts?.checked;
    return check == PowerCheck.failed &&
        (read == null || (looked?.isAfter(read) ?? false));
  }

  /// Whether [cuts] tells how it is now, and not only how it was.
  bool isCurrent(PlaceCuts cuts) =>
      cuts.scheduled ||
      !(power?.paused ?? false) && !failedFor(cuts) && cuts.isCurrentAt(now);

  bool isOff(Place place) => switch (cutsAt(place)) {
    final cuts? => cuts.outages.isNotEmpty && isCurrent(cuts),
    null => false,
  };

  /// There was a cut at [place] when it was last read, and nobody knows since.
  bool wasOff(Place place) => switch (cutsAt(place)) {
    final cuts? => cuts.outages.isNotEmpty && !isCurrent(cuts),
    null => false,
  };

  PowerState copyWith({
    DateTime? now,
    PowerSetup? setup,
    PowerNow? Function()? power,
    PowerCheck? check,
    DateTime? looked,
    bool? finding,
    String? Function()? picked,
    Map<String, PowerAround>? around,
    bool? readingAround,
    Map<String, PowerLog>? logs,
  }) => PowerState(
    now: now ?? this.now,
    setup: setup ?? this.setup,
    power: power != null ? power() : this.power,
    check: check ?? this.check,
    looked: looked ?? this.looked,
    finding: finding ?? this.finding,
    picked: picked != null ? picked() : this.picked,
    around: around ?? this.around,
    readingAround: readingAround ?? this.readingAround,
    logs: logs ?? this.logs,
  );

  @override
  List<Object?> get props => [
    now,
    setup,
    power,
    check,
    looked,
    finding,
    picked,
    around,
    readingAround,
    logs,
  ];
}

/// The Power tab: the places watched, the cuts at and around them, and the
/// hours they were without power.
class PowerCubit extends Cubit<PowerState> {
  PowerCubit(this._phone) : super(PowerState(now: _phone.clock()));

  /// Showing the tab again looks again once the last look is this old.
  static const lookAgain = Duration(minutes: 2);

  /// Left open, it looks again this often.
  static const lookOpen = Duration(minutes: 15);

  final NowRepository _phone;

  /// Runs while the tab is on screen.
  Timer? _minutes;

  /// The place whose surroundings are being read, and the turn it is: picking
  /// another place ends the reading for this one.
  String? _readingFor;
  int _turn = 0;

  bool get _onScreen => _minutes != null;

  /// When cuts were last looked for, here or by the app's refresh.
  DateTime? get _lastLook {
    final PowerState(:looked, :power) = state;
    final read = power?.checked;
    return looked == null || (read?.isAfter(looked) ?? false) ? read : looked;
  }

  /// The tab came on screen, or left it. While it is there its times move on
  /// and it keeps looking; EDLCare is asked for the areas around only then.
  void watch({required bool onScreen}) {
    if (onScreen == _onScreen || isClosed) {
      return;
    }
    if (onScreen) {
      _minutes = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
      unawaited(_readAround());
    } else {
      _minutes?.cancel();
      _minutes = null;
    }
  }

  /// A minute on: load shedding may have begun or ended, and it may be time to
  /// look again.
  void _tick() {
    final looked = _lastLook;
    unawaited(
      looked != null && _phone.clock().difference(looked) >= lookOpen
          ? check()
          : _showStored(),
    );
  }

  /// Shows the places and what was last read, starting with one without power if
  /// there is any, then looks again unless it looked a moment ago.
  Future<void> show() async {
    await _showStored(opening: await _phone.powerSetup());
    final looked = _lastLook;
    if (looked == null || state.now.difference(looked) >= lookAgain) {
      await _look();
    }
    await _follow();
  }

  /// Looks again, done when each place's own area has answered; their load
  /// shedding groups and the cuts around follow.
  Future<void> check() async {
    await _look();
    unawaited(_follow());
  }

  Future<void> _look() async {
    if (isClosed || (state.setup?.ready.isEmpty ?? true)) {
      return;
    }
    emit(state.copyWith(check: PowerCheck.checking, looked: _phone.clock()));
    await _phone.refreshPower();
    final status = await _phone.status(NowRepository.powerSource);
    await _showStored();
    if (isClosed) {
      return;
    }
    // Paused, EDLCare wasn't asked: its last error is old news.
    final paused = state.power?.paused ?? false;
    emit(
      state.copyWith(
        check: paused || status.lastError == null
            ? PowerCheck.done
            : PowerCheck.failed,
      ),
    );
  }

  /// What can take a while, once the places' own cuts show: finding a new
  /// place's load shedding group, and the cuts around.
  Future<void> _follow() async {
    if (isClosed) {
      return;
    }
    if (!state.finding && await _phone.groupsDue()) {
      if (isClosed) {
        return;
      }
      emit(state.copyWith(finding: true));
      await _phone.refreshGroups();
      await _showStored();
      if (isClosed) {
        return;
      }
      emit(state.copyWith(finding: false));
    }
    await _readAround();
  }

  /// Reads the areas around the place shown, for as long as it is.
  Future<void> _readAround() async {
    final place = state.shown;
    if (!_onScreen ||
        place == null ||
        !place.ready ||
        _readingFor == place.id) {
      return;
    }
    _readingFor = place.id;
    final turn = ++_turn;
    emit(state.copyWith(readingAround: true));
    await _phone.refreshAround(
      place,
      looking: () => _onScreen && turn == _turn,
      onRead: () => unawaited(_showAround(place)),
    );
    if (turn == _turn) {
      _readingFor = null;
      await _showAround(place);
      if (!isClosed) {
        emit(state.copyWith(readingAround: false));
      }
    }
  }

  Future<void> _showAround(Place place) async {
    final around = await _phone.powerAround(place);
    if (!isClosed) {
      emit(state.copyWith(around: {...state.around, place.id: around}));
    }
  }

  /// Shows another place.
  void pick(Place place) {
    emit(state.copyWith(picked: () => place.id));
    unawaited(_showAround(place).then((_) => _readAround()));
  }

  /// A new place's ID.
  String newId() => 'place-${_phone.clock().microsecondsSinceEpoch}';

  /// The name a new place starts with: Home, then Work, then "Place 3".
  String newName() {
    final taken = {for (final place in _setup.places) place.name};
    for (final name in const ['Home', 'Work']) {
      if (!taken.contains(name)) {
        return name;
      }
    }
    return 'Place ${_setup.places.length + 1}';
  }

  /// Keeps [place], new or changed, and shows it, then looks for cuts at it (in
  /// the background, so its page can close).
  Future<void> save(Place place) async {
    await _save(_setup.withPlace(place), picked: place.id);
    unawaited(check());
  }

  /// Stops watching a place; gives where it was, so it can be put back.
  Future<int> remove(String id) async {
    final index = _setup.places.indexWhere((place) => place.id == id);
    await _save(
      _setup.without(id),
      picked: state.picked == id ? null : state.picked,
    );
    return index;
  }

  /// Puts a removed place back.
  Future<void> restore(Place place, int index) =>
      _save(_setup.inserted(place, index), picked: place.id);

  PowerSetup get _setup => state.setup ?? const PowerSetup();

  Future<void> _save(PowerSetup setup, {String? picked}) async {
    await _phone.savePowerSetup(setup);
    if (isClosed) {
      return;
    }
    emit(state.copyWith(setup: setup, picked: () => picked));
    await _showStored();
  }

  /// Shows what the phone has: the cuts at each place, their logs, and the cuts
  /// around the one shown. [opening] with the places watched may change which
  /// one that is; from then on only a tap does.
  Future<void> _showStored({PowerSetup? opening}) async {
    final power = await _phone.powerNow();
    final logs = await _phone.powerLogs();
    if (isClosed) {
      return;
    }
    var next = state.copyWith(
      now: _phone.clock(),
      setup: opening,
      power: () => power,
      logs: logs,
    );
    if (opening != null) {
      final places = [?next.shown, ...opening.places];
      next = next.copyWith(
        picked: () => places.where(next.isOff).firstOrNull?.id ?? next.picked,
      );
    }
    emit(next);
    if (next.shown case final place? when place.ready) {
      await _showAround(place);
    }
  }

  @override
  Future<void> close() {
    _minutes?.cancel();
    _minutes = null;
    return super.close();
  }
}
