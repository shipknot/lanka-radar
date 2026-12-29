import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/power_cuts.dart';
import 'package:lanka_radar/core/format/outages.dart';

/// How far a cut has come: from when the power went to when it should be back,
/// with a knob where [now] is. Without an end it only says since when, and the
/// line runs out.
class OffBar extends StatelessWidget {
  const OffBar({required this.cuts, required this.now, super.key});

  final PlaceCuts cuts;
  final DateTime now;

  /// Where the knob is while nobody says when the power is back.
  static const _openEnded = 0.42;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final until = cuts.until;
    final from = cuts.off!.at;
    final share = until == null
        ? _openEnded
        : until.isAfter(now) && until.isAfter(from)
        ? now.difference(from).inSeconds / until.difference(from).inSeconds
        : 1.0;
    final words = AppText.detail(
      context,
    ).copyWith(fontSize: 13.8, fontFeatures: tabular);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 16,
          child: DrawIn(
            builder: (context, drawn) => CustomPaint(
              painter: _BarPainter(
                share: share.clamp(0, 1) * drawn,
                open: until == null,
                color: colors.tertiary,
                track: colors.surfaceContainerHigh,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          children: [
            Text(offSince(cuts, now: now)!, style: words),
            if (backBy(cuts, now: now) case final back?)
              Text(
                back,
                style: words.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              Text('No end time yet', style: words),
          ],
        ),
      ],
    );
  }
}

class _BarPainter extends CustomPainter {
  const _BarPainter({
    required this.share,
    required this.open,
    required this.color,
    required this.track,
  });

  final double share;

  /// Without an end: the track fades out.
  final bool open;
  final Color color;
  final Color track;

  static const _thick = 8.0;
  static const _knob = 8.0;
  static const _ring = 13.0;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    RRect bar(double width) => RRect.fromLTRBR(
      0,
      middle - _thick / 2,
      width,
      middle + _thick / 2,
      const Radius.circular(_thick / 2),
    );
    final knob = Offset(
      (size.width * share).clamp(_knob, size.width - _knob),
      middle,
    );
    canvas
      ..drawRRect(
        bar(size.width),
        open
            ? (Paint()
                ..shader = LinearGradient(
                  colors: [track, track, track.withValues(alpha: 0)],
                  stops: const [0, 0.5, 1],
                ).createShader(Offset.zero & size))
            : (Paint()..color = track),
      )
      ..drawRRect(bar(knob.dx), Paint()..color = color)
      ..drawCircle(knob, _ring, Paint()..color = color.withValues(alpha: 0.25))
      ..drawCircle(knob, _knob, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.share != share ||
      old.open != open ||
      old.color != color ||
      old.track != track;
}
