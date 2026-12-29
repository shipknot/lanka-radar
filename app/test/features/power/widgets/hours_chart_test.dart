import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_log.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/power/widgets/hours_chart.dart';

void main() {
  final now = DateTime(2026, 12, 28, 20);

  SeenCut cut(int day, int hour, int hours) {
    final from = DateTime(2026, 12, day, hour);
    final to = from.add(Duration(hours: hours));
    return SeenCut(key: '$from', from: from, seen: to, to: to);
  }

  /// With a look on every day since, but for the [missed] ones of December.
  PowerLog log(
    DateTime since, [
    List<SeenCut> cuts = const [],
    Set<int> missed = const {},
  ]) => PowerLog(
    spot: 'home',
    since: since,
    looked: now,
    days: {
      for (var back = daysBetween(since, now); back >= 0; back--)
        if (DateTime(now.year, now.month, now.day - back) case final day
            when day.month != 12 || !missed.contains(day.day))
          day,
    },
    cuts: cuts,
  );

  final month = log(DateTime(2026, 11, 2), [cut(24, 9, 2), cut(26, 14, 4)]);

  Future<void> show(WidgetTester tester, PowerLog log) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: ListView(
          children: [
            HoursWithoutPower(key: ValueKey(log), log: log, now: now),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    ),
  );

  testWidgets('sums up the days it covers', (tester) async {
    final four = DateTime(2026, 12, 24, 8);
    final today = DateTime(2026, 12, 28, 8);
    for (final (log, sum) in [
      (month, '6 hours in the last 30 days'),
      (log(DateTime(2026, 11, 2)), 'none seen in the last 30 days'),
      (log(four, [cut(26, 14, 4)]), '4 hours since 24 December'),
      (log(four), 'none seen since 24 December'),
      (log(four, const [], {25, 26}), 'none seen on 3 days checked'),
      (
        log(DateTime(2026, 11, 2), [cut(26, 14, 4)], {10, 11}),
        '4 hours on 28 days checked',
      ),
      (log(four, const [], {25, 26, 27, 28}), 'none seen on 1 day checked'),
      (log(today, [cut(28, 14, 2)]), '2 hours today'),
      (log(today), 'counted from today'),
    ]) {
      await show(tester, log);
      expect(find.text(sum), findsOneWidget, reason: sum);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('names the days without power', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, month);

    expect(
      find.bySemanticsLabel('2 hours on 24 Dec, 4 hours on 26 Dec'),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('a finger reads a day at a time, and the page still scrolls', (
    tester,
  ) async {
    final ticks = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          ticks.add(call.arguments);
        }
        return null;
      },
    );
    await show(tester, month);
    await tester.pumpAndSettle();
    final chart = tester.getRect(
      find.descendant(
        of: find.byType(HoursWithoutPower),
        matching: find.byType(RawGestureDetector),
      ),
    );

    // Past the first few pixels, which tell a drag from a tap: three days on.
    final finger = await tester.startGesture(chart.center);
    await finger.moveBy(const Offset(20, 0));
    await tester.pumpAndSettle();
    ticks.clear();
    for (var day = 0; day < 3; day++) {
      await finger.moveBy(Offset(chart.width / 30, 0));
      await tester.pump();
    }
    expect(ticks, hasLength(3));
    await finger.up();
    await tester.pumpAndSettle();

    await tester.drag(find.byType(HoursWithoutPower), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      greaterThan(0),
    );
  });
}
