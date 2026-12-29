import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/data/now_repository.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/cubit/power_cubit.dart';

import '../../../helpers/fake_branch.dart';
import '../../../helpers/fake_sources.dart';

/// In Gampaha's area too, away from every cut there.
const _work = Place(
  id: 'work',
  name: 'Work',
  province: westernNorth,
  area: gampaha,
  point: (lat: 7.2, lon: 79.9),
);

void main() {
  late AppDatabase database;
  late FakeSources sources;
  late NowRepository phone;
  late DateTime now;

  setUp(() {
    database = memoryDatabase();
    sources = FakeSources();
    now = DateTime(2026, 10, 20, 11);
    phone = sources.repository(database, now: () => now);
  });

  tearDown(() => database.close());

  Future<PowerCubit> open(List<Place> places) async {
    await phone.savePowerSetup(PowerSetup(places: places));
    final cubit = PowerCubit(phone);
    addTearDown(cubit.close);
    return cubit;
  }

  test('opens on the place without power', () async {
    await phone.savePowerSetup(const PowerSetup(places: [_work, home]));
    await phone.refreshPower();
    final cubit = await open(const [_work, home]);

    await cubit.show();

    expect(cubit.state.shown, home);
    expect(cubit.state.isOff(home), isTrue);
    expect(cubit.state.isOff(_work), isFalse);
  });

  test("stays on the place shown when another's power goes", () async {
    final cubit = await open(const [_work, home]);

    await cubit.show();

    expect(cubit.state.isOff(home), isTrue);
    expect(cubit.state.shown, _work);
    cubit.pick(home);
    expect(cubit.state.shown, home);
  });

  test('looks again only when the last look is not from just now', () async {
    final cubit = await open(const [home]);
    await cubit.show();
    now = now.add(const Duration(minutes: 1));
    await cubit.show();
    expect(sources.areaQueries, ['49']);

    now = now.add(const Duration(minutes: 1));
    await cubit.show();
    expect(sources.areaQueries, ['49', '49']);
  });

  test("the app's own look counts as one", () async {
    final cubit = await open(const [home]);
    now = now.add(const Duration(minutes: 10));
    await phone.refreshPower();
    now = now.add(const Duration(minutes: 1));

    await cubit.show();

    expect(sources.areaQueries, ['49']);
    expect(cubit.state.isOff(home), isTrue);
  });

  test(
    'a place is off only while someone knows, and was off after that',
    () async {
      final cubit = await open(const [home, _work]);
      await cubit.show();
      expect(cubit.state.isOff(home), isTrue);
      expect(cubit.state.wasOff(home), isFalse);

      now = now.add(const Duration(minutes: 5));
      sources.offline = true;
      await cubit.check();
      expect(cubit.state.isOff(home), isFalse);
      expect(cubit.state.wasOff(home), isTrue);
      expect(cubit.state.wasOff(_work), isFalse);
      await pumpEventQueue();
    },
  );

  test('says when EDLCare did not answer', () async {
    sources.offline = true;
    final cubit = await open(const [home]);
    await cubit.show();
    expect(cubit.state.check, PowerCheck.failed);

    sources.offline = false;
    await cubit.check();
    expect(cubit.state.check, PowerCheck.done);
    // The load shedding groups follow.
    await pumpEventQueue();
  });

  test('reads the areas around only while it is on screen', () async {
    final cubit = await open(const [home]);
    await cubit.show();
    expect(sources.areaQueries, ['49']);

    cubit.watch(onScreen: true);
    await pumpEventQueue();
    expect(sources.areaQueries, hasLength(7));
    expect(cubit.state.around['home']!.whole, isTrue);
    expect(cubit.state.readingAround, isFalse);
    cubit.watch(onScreen: false);
  });

  test('stops reading them when it leaves the screen', () async {
    final cubit = await open(const [home]);
    await cubit.show();

    cubit.watch(onScreen: true);
    await cubit.stream.firstWhere((state) => state.around.isNotEmpty);
    cubit.watch(onScreen: false);
    await pumpEventQueue();

    expect(sources.areaQueries.length, lessThan(7));
    expect(cubit.state.around['home']!.whole, isFalse);
  });

  test('without the place shown, shows the next, and back with it', () async {
    final cubit = await open(const [home, _work]);
    await cubit.show();

    final index = await cubit.remove('home');
    expect(cubit.state.shown, _work);

    await cubit.restore(home, index);
    expect(cubit.state.setup!.places, [home, _work]);
    expect(cubit.state.shown, home);
  });

  test('names a new place by what is taken', () async {
    final cubit = await open(const []);
    await cubit.show();
    expect(cubit.newName(), 'Home');

    await cubit.save(home);
    expect(cubit.newName(), 'Work');
    await cubit.save(_work);
    expect(cubit.newName(), 'Place 3');
    await pumpEventQueue();
  });
}
