import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/features/home/widgets/each_minute.dart';

/// [minute] minutes past nine.
DateTime nine(int minute) => DateTime(2026, 12, 28, 9, minute);

void main() {
  late DateTime clock;

  /// The times it was built with.
  late List<DateTime> built;
  late Widget minutes;

  setUp(() {
    clock = DateTime(2026, 12, 28, 9, 0, 40);
    built = [];
    minutes = EachMinute(
      now: () => clock,
      builder: (context, minute) {
        built.add(minute);
        return const SizedBox();
      },
    );
  });

  testWidgets('builds as each minute begins, and waits while hidden', (
    tester,
  ) async {
    Future<void> pass(Duration time) {
      clock = clock.add(time);
      return tester.pump(time);
    }

    await tester.pumpWidget(TickerMode(enabled: true, child: minutes));
    await pass(const Duration(seconds: 19));
    expect(built, [nine(0)]);
    await pass(const Duration(seconds: 1));
    expect(built, [nine(0), nine(1)]);
    await pass(const Duration(minutes: 1));
    expect(built, [nine(0), nine(1), nine(2)]);

    await tester.pumpWidget(TickerMode(enabled: false, child: minutes));
    built.clear();
    await pass(const Duration(minutes: 5));
    expect(built, isEmpty);

    // Shown again, it catches up.
    await tester.pumpWidget(TickerMode(enabled: true, child: minutes));
    expect(built, [nine(7)]);
    await pass(const Duration(minutes: 1));
    expect(built, [nine(7), nine(8)]);
  });

  testWidgets('catches up at once when the phone wakes', (tester) async {
    void go(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    go([AppLifecycleState.resumed]);
    await tester.pumpWidget(minutes);

    go([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    clock = clock.add(const Duration(minutes: 25));
    go([
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pump();

    expect(built, [nine(0), nine(25)]);
  });
}
