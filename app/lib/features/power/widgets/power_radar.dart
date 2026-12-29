import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/features/power/place_status.dart';

/// The radar's sweep: it turns while EDLCare answers, rests before there is
/// anything to look for, and is gone when what shows isn't from now.
enum RadarSweep { turning, resting, gone }

/// The cuts around a place, where they are: the place in the middle, north up,
/// with rings to tell how far. Planned work is orange and large, breakdowns are
/// quiet dots that grow with the homes they cut off. The [sweep] lights each as
/// it passes.
class PowerRadar extends StatefulWidget {
  const PowerRadar({
    required this.icon,
    required this.power,
    required this.label,
    this.cuts = const [],
    this.sweep = RadarSweep.turning,
    super.key,
  });

  /// The place's icon.
  final IconData icon;
  final PlacePower power;

  /// What it shows, for a screen reader.
  final String label;
  final List<NearbyCut> cuts;
  final RadarSweep sweep;

  /// How wide it is where there is room.
  static const width = 320.0;

  @override
  State<PowerRadar> createState() => _PowerRadarState();
}

class _PowerRadarState extends State<PowerRadar>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: Motion.scan);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(PowerRadar old) {
    super.didUpdateWidget(old);
    _follow();
  }

  void _follow() {
    final moving =
        widget.sweep == RadarSweep.turning &&
        !MediaQuery.disableAnimationsOf(context);
    if (moving && !_turn.isAnimating) {
      _turn.repeat();
    } else if (!moving && _turn.isAnimating) {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      image: true,
      label: widget.label,
      child: ExcludeSemantics(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PowerRadar.width),
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale = _Scale(constraints.maxWidth);
                  final dots = [
                    for (final near in widget.cuts)
                      _Dot.of(near, scale, colors),
                  ]..sort((a, b) => a.radius.compareTo(b.radius));
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: _GroundPainter(
                            scale: scale,
                            color: colors.primary,
                            label: AppText.detail(
                              context,
                            ).copyWith(fontSize: 11),
                            scaler: MediaQuery.textScalerOf(
                              context,
                            ).clamp(maxScaleFactor: 1.3),
                          ),
                        ),
                      ),
                      // The only part painted for each frame.
                      AnimatedOpacity(
                        duration: Motion.of(context, Motion.long),
                        opacity: widget.sweep == RadarSweep.gone ? 0 : 1,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _SweepPainter(
                              turn: _turn,
                              scale: scale,
                              color: colors.primary,
                              dots: dots,
                            ),
                          ),
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: Motion.of(context, Motion.long),
                        child: RepaintBoundary(
                          key: ValueKey(Object.hashAll(widget.cuts)),
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _DotsPainter(dots),
                          ),
                        ),
                      ),
                      Center(
                        child: _Middle(icon: widget.icon, power: widget.power),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The place: orange with a soft halo when its power is off, teal when it is
/// on.
class _Middle extends StatelessWidget {
  const _Middle({required this.icon, required this.power});

  final IconData icon;
  final PlacePower power;

  static const radius = 17.0;
  static const _halo = 27.0;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (ground, ink) = switch (power) {
      PlacePower.on => (colors.primary, colors.surface),
      PlacePower.off => (colors.tertiary, colors.surface),
      PlacePower.unknown => (
        colors.surfaceContainerHigh,
        colors.onSurfaceVariant,
      ),
    };
    return AnimatedContainer(
      duration: Motion.of(context, Motion.medium),
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: ground,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: ground.withValues(alpha: power == PlacePower.off ? 0.22 : 0),
            spreadRadius: power == PlacePower.off ? _halo - radius : 0,
          ),
        ],
      ),
      child: Icon(icon, size: 21, color: ink),
    );
  }
}

/// Where things are on a radar this wide.
@immutable
final class _Scale {
  const _Scale(this.width);

  final double width;

  Offset get centre => Offset(width / 2, width / 2);

  /// The outer ring's, with room around it for what is on it.
  double get radius => width / 2 - 10;

  double of(double km) => radius * km / aroundKm;

  @override
  bool operator ==(Object other) => other is _Scale && other.width == width;

  @override
  int get hashCode => width.hashCode;
}

/// A cut on the radar.
@immutable
final class _Dot {
  const _Dot({
    required this.at,
    required this.radius,
    required this.color,
    required this.turn,
    required this.small,
  });

  factory _Dot.of(NearbyCut near, _Scale scale, ColorScheme colors) {
    final homes = near.cut.customers;
    final planned = near.cut.kind == OutageKind.maintenance;
    final small = !planned && homes < 2;
    final radius = planned
        ? 9.0
        : small
        ? 2.2
        : math.min(3.6 + homes * 0.28, 8.5);
    // One nearer than the place's own circle would hide under it.
    final away = math.max(scale.of(near.km), _Middle.radius + radius + 3);
    final angle = near.turn * 2 * math.pi;
    return _Dot(
      at: scale.centre + Offset(math.sin(angle), -math.cos(angle)) * away,
      radius: radius,
      color: planned
          ? colors.tertiary
          : small
          ? colors.outline
          : colors.onSurfaceVariant,
      turn: near.turn,
      small: small,
    );
  }

  final Offset at;
  final double radius;
  final Color color;
  final double turn;

  /// A single home's.
  final bool small;

  @override
  bool operator ==(Object other) =>
      other is _Dot &&
      other.at == at &&
      other.radius == radius &&
      other.color == color;

  @override
  int get hashCode => Object.hash(at, radius, color);
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter({
    required this.scale,
    required this.color,
    required this.label,
    required this.scaler,
  });

  final _Scale scale;
  final Color color;
  final TextStyle label;
  final TextScaler scaler;

  /// In kilometres.
  static const _rings = [2, 5, 10];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = scale.centre;
    canvas.drawCircle(
      centre,
      scale.radius,
      Paint()
        ..shader = ui.Gradient.radial(centre, scale.radius, [
          color.withValues(alpha: 0.16),
          color.withValues(alpha: 0.02),
        ]),
    );
    final line = Paint()..style = PaintingStyle.stroke;
    for (final km in _rings) {
      final radius = scale.of(km.toDouble());
      canvas.drawCircle(
        centre,
        radius,
        line..color = color.withValues(alpha: km == _rings.last ? 0.34 : 0.2),
      );
      final text = TextPainter(
        text: TextSpan(text: '$km km', style: label),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      // Inside its ring, but for the first, where the place's halo is.
      final top = km == _rings.first ? radius + 2 : radius - text.height - 2;
      text
        ..paint(canvas, centre + Offset(5, top))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old.scale != scale ||
      old.color != color ||
      old.label != label ||
      old.scaler != scaler;
}

/// The sweep with its trail, and a ring that spreads from each cut it has just
/// passed.
class _SweepPainter extends CustomPainter {
  _SweepPainter({
    required this.turn,
    required this.scale,
    required this.color,
    required this.dots,
  }) : _beam = Paint()
         ..shader = ui.Gradient.sweep(
           Offset.zero,
           [color.withValues(alpha: 0), color.withValues(alpha: 0.34)],
           null,
           TileMode.clamp,
           _from,
           _from + _trail * 2 * math.pi,
         ),
       super(repaint: turn);

  final Animation<double> turn;
  final _Scale scale;
  final Color color;
  final List<_Dot> dots;

  /// How much of a turn the trail covers, and how long a ring spreads.
  static const _trail = 0.25;

  /// Where the trail begins before it is turned. Not at zero: the gradient's
  /// end meets its start there, which would show as a thin line.
  static const _from = math.pi / 2;

  final Paint _beam;
  final _ring = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final at = turn.value;
    final centre = scale.centre;
    // Zero is twelve o'clock, a quarter back from the canvas's own.
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate((at - 0.25 - _trail) * 2 * math.pi - _from)
      ..drawArc(
        Rect.fromCircle(center: Offset.zero, radius: scale.radius),
        _from,
        _trail * 2 * math.pi,
        true,
        _beam,
      )
      ..restore();
    if (!turn.isAnimating) {
      return;
    }
    for (final dot in dots) {
      final since = (at - dot.turn) % 1 / _trail;
      if (since < 1) {
        final spread = Curves.easeOut.transform(since);
        canvas.drawCircle(
          dot.at,
          dot.radius * (1 + spread * (dot.small ? 2.2 : 3.4)),
          _ring
            ..color = dot.color.withValues(
              alpha: (dot.small ? 0.5 : 0.7) * (1 - spread),
            ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SweepPainter old) =>
      old.scale != scale || old.color != color || !listEquals(old.dots, dots);
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.dots);

  final List<_Dot> dots;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final dot in dots) {
      canvas.drawCircle(dot.at, dot.radius, paint..color = dot.color);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => !listEquals(old.dots, dots);
}
