import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/place_status.dart';
import 'package:lanka_radar/features/power/widgets/power_radar.dart';

void main() {
  final colors = AppTheme.light.colorScheme;

  NearbyCut cut(
    OutageKind kind,
    int homes, {
    required double km,
    required double turn,
  }) => NearbyCut(
    Outage(kind: kind, customers: homes, shapes: const []),
    km: km,
    turn: turn,
  );

  Future<void> show(
    WidgetTester tester, {
    List<NearbyCut> cuts = const [],
    RadarSweep sweep = RadarSweep.turning,
    bool still = false,
    bool shown = true,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: TickerMode(
          enabled: shown,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: PowerRadar.width,
              child: PowerRadar(
                icon: AppIcons.homePlace,
                power: PlacePower.on,
                cuts: cuts,
                sweep: sweep,
                label: 'Cuts within 10 km: 2',
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Whether a dot is painted at [at]; its colour is the last one painted.
  PaintPattern dot(Offset at, double radius, {Color? last}) =>
      paints..something(
        (method, arguments) =>
            method == #drawCircle &&
            ((arguments[0] as Offset) - at).distance < 0.5 &&
            arguments[1] == radius &&
            (last == null ||
                (arguments[2] as Paint).color.toARGB32() == last.toARGB32()),
      );

  testWidgets('puts each cut where it is, north up', (tester) async {
    await show(
      tester,
      still: true,
      cuts: [
        cut(OutageKind.maintenance, 211, km: 5, turn: 0.25),
        cut(OutageKind.breakdown, 1, km: 10, turn: 0),
      ],
    );

    // 10 km is 150 of the radar's 160 from the middle to its edge.
    final radar = find.byType(PowerRadar);
    expect(radar, dot(const Offset(235, 160), 9, last: colors.tertiary));
    expect(radar, dot(const Offset(160, 10), 2.2));
  });

  testWidgets("a cut next door isn't hidden under the place", (tester) async {
    await show(
      tester,
      still: true,
      cuts: [cut(OutageKind.maintenance, 83, km: 0.4, turn: 0.5)],
    );

    expect(
      find.byType(PowerRadar),
      dot(const Offset(160, 160 + 17 + 9 + 3), 9),
    );
  });

  testWidgets('turns while it is shown, and only then', (tester) async {
    await show(tester);
    expect(tester.hasRunningAnimations, isTrue);

    await show(tester, shown: false);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);

    await show(tester);
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);

    await show(tester, sweep: RadarSweep.resting);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('stands still with animations off', (tester) async {
    await show(tester, still: true);

    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('says in words what it shows', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, still: true);

    expect(find.bySemanticsLabel('Cuts within 10 km: 2'), findsOneWidget);
    semantics.dispose();
  });
}
