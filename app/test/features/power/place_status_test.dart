import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';
import 'package:lanka_radar/features/power/place_status.dart';

import '../../helpers/fake_sources.dart';

void main() {
  final now = DateTime(2026, 10, 20, 11);
  final checked = DateTime(2026, 10, 20, 10, 50);
  final outages = parseOutages(fixture('edlcare_outages_49.json'));
  final atHome = outagesAt(outages, gampahaHome);
  final slots = [
    for (final slot in parseSchedule(fixture('edlcare_load_shedding.json')))
      if (slot.group == 'V') slot,
  ];

  PlaceStatus status({
    Place place = home,
    List<Outage> cuts = const [],
    List<PlannedCut> ahead = const [],
    PowerCheck check = PowerCheck.done,
    DateTime? read,
    bool never = false,
    DateTime? looked,
    bool paused = false,
    SheddingGap? gap,
  }) => placeStatus(
    PowerState(
      now: now,
      setup: PowerSetup(places: [place]),
      check: check,
      looked: looked ?? checked,
      power: PowerNow(
        places: [
          if (place.ready)
            PlaceCuts(
              place: place,
              outages: cuts,
              ahead: ahead,
              checked: never ? null : read ?? checked,
              gap: gap,
            ),
        ],
        paused: paused,
      ),
    ),
    place,
  );

  test('asks to finish a place that has no area or point', () {
    final none = status(
      place: const Place(id: 'home', name: 'Home'),
    );

    expect(none.title, 'Finish setting up Home');
    expect(none.why, 'Pick its CEB area and where it is.');
    expect(none.action, StatusAction.finish);
    expect(none.live, isFalse);
    expect(
      status(
        place: const Place(id: 'home', name: 'Home', area: gampaha),
      ).why,
      'Set where it is.',
    );
  });

  test('the first look says it is looking', () {
    final first = status(check: PowerCheck.checking, never: true);

    expect(first.title, 'Checking Home');
    expect(first.power, PlacePower.unknown);
    expect(first.live, isTrue);
  });

  test('a first look that failed says so, and can be tried again', () {
    final failed = status(check: PowerCheck.failed, never: true);

    expect(failed.title, "Couldn't check Home");
    expect(failed.power, PlacePower.unknown);
    expect(failed.action, StatusAction.retry);
    expect(failed.live, isFalse);
  });

  test('paused before the first look, it promises nothing', () {
    final paused = status(paused: true, never: true);

    expect(paused.title, "Can't check Home yet");
    expect(paused.why, 'EDLCare is paused for now.');
    expect(paused.action, isNull);
  });

  test('without a cut, the power is on', () {
    final on = status();

    expect(on.power, PlacePower.on);
    expect(on.title, 'Power is on at Home');
    expect(on.why, 'No cuts reported');
    expect(on.note, isNull);
    expect(on.live, isTrue);
  });

  test('without a cut, load shedding due today is said', () {
    expect(status(ahead: slots).why, 'Load shedding today, 19:30 to 20:30');
    expect(status(ahead: [slots.last]).why, 'No cuts reported');
  });

  test("without a cut, what isn't known of load shedding is said", () {
    final group = status(gap: SheddingGap.group);
    expect(group.title, 'No cuts reported at Home');
    expect(group.why, 'Load shedding is on in some areas, maybe here too');
    final schedule = status(gap: SheddingGap.schedule);
    expect(schedule.title, 'No cuts reported at Home');
    expect(schedule.why, "Couldn't check load shedding");

    expect(status(gap: SheddingGap.schedule, cuts: atHome).why, 'A breakdown');
  });

  test('a cut says why', () {
    final off = status(cuts: atHome);

    expect(off.power, PlacePower.off);
    expect(off.title, 'No power at Home');
    expect(off.why, 'A breakdown');
    expect(off.live, isTrue);
  });

  test('several cuts say how many', () {
    expect(
      status(cuts: [...atHome, outages.last]).why,
      'A breakdown, and 1 more',
    );
  });

  test("when EDLCare didn't answer, what shows is told as past", () {
    final later = now.subtract(const Duration(minutes: 1));
    final on = status(check: PowerCheck.failed, looked: later);

    expect(on.title, 'Power was on at Home');
    expect(on.note, "Couldn't check, last seen 10:50");
    expect(on.action, StatusAction.retry);
    expect(on.live, isFalse);
    expect(
      status(check: PowerCheck.failed, looked: later, cuts: atHome).title,
      'Power was off at Home',
    );
  });

  test("another place's area that didn't answer leaves this one be", () {
    final on = status(
      check: PowerCheck.failed,
      looked: checked.subtract(const Duration(minutes: 1)),
    );

    expect(on.title, 'Power is on at Home');
    expect(on.action, isNull);
    expect(on.live, isTrue);
  });

  test('a look too old is told as past, and is no longer live', () {
    final early = DateTime(2026, 10, 20, 5, 10);
    final old = status(read: early);

    expect(old.title, 'Power was on at Home');
    expect(old.note, 'Last seen 05:10');
    expect(old.live, isFalse);
    expect(status(read: early, check: PowerCheck.checking).live, isTrue);
  });

  test('paused, it says so with when it last looked', () {
    final paused = status(paused: true);

    expect(paused.title, 'Power was on at Home');
    expect(paused.note, 'EDLCare is paused for now. Last checked 10:50.');
    expect(paused.action, isNull);
    expect(paused.live, isFalse);
  });

  test('load shedding on now goes by its schedule, whoever answers', () {
    final off = status(
      cuts: [slots.first.asOutage],
      check: PowerCheck.failed,
      looked: now,
    );

    expect(off.title, 'No power at Home');
    expect(off.why, 'Load shedding');
  });
}
