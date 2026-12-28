import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/motion.dart';

/// A number whose digits roll to the next one, each from the digit in its
/// place, the last one first. Decimals are quieter.
class RollingNumber extends StatefulWidget {
  const RollingNumber({
    required this.text,
    required this.style,
    required this.quiet,
    super.key,
  });

  /// Such as "1,250" or "327.94".
  final String text;

  /// With tabular figures, so every digit rolls in place.
  final TextStyle style;

  /// The colour of the decimals.
  final Color quiet;

  @override
  State<RollingNumber> createState() => _RollingNumberState();
}

class _RollingNumberState extends State<RollingNumber>
    with SingleTickerProviderStateMixin {
  /// How much later each digit starts than the one on its right.
  static const _apart = Duration(milliseconds: 35);
  static const _curve = Cubic(0.2, 0.85, 0.2, 1);

  late final _roll = AnimationController(vsync: this);

  /// The digits the roll started from, the last one first; zeros before it.
  List<double> _from = const [];

  final _glyphs = <(String, bool), TextPainter>{};
  TextStyle? _style;
  TextScaler? _scaler;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_roll.isDismissed) {
      _start();
    }
  }

  @override
  void didUpdateWidget(RollingNumber old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _from = _standing(old.text);
      _roll.value = 0;
      _start();
    }
  }

  @override
  void dispose() {
    _roll.dispose();
    _forgetGlyphs();
    super.dispose();
  }

  void _start() {
    final later = _digits(widget.text).length - 1;
    _roll
      ..duration = Motion.roll + _apart * math.max(0, later)
      ..run(context);
  }

  /// The digits of [text], the last one first.
  static List<int> _digits(String text) => [
    for (final character in text.split('').reversed) ?int.tryParse(character),
  ];

  /// Where each digit of [text] stands on its roll, the last one first: 3.5 is
  /// halfway from a 3 to a 4.
  List<double> _standing(String text) {
    final time = _roll.value * (_roll.duration ?? Motion.roll).inMilliseconds;
    return [
      for (final (index, digit) in _digits(text).indexed)
        switch (index < _from.length ? _from[index] : 0.0) {
          final from =>
            from +
                (digit - from) *
                    _curve.transform(
                      ((time - _apart.inMilliseconds * index) /
                              Motion.roll.inMilliseconds)
                          .clamp(0.0, 1.0),
                    ),
        },
    ];
  }

  void _forgetGlyphs() {
    for (final glyph in _glyphs.values) {
      glyph.dispose();
    }
    _glyphs.clear();
  }

  TextPainter _glyph(String character, {required bool quiet}) =>
      _glyphs[(character, quiet)] ??= TextPainter(
        text: TextSpan(
          text: character,
          style: quiet ? _style!.copyWith(color: widget.quiet) : _style,
        ),
        textDirection: TextDirection.ltr,
        textScaler: _scaler!,
      )..layout();

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    if (_style != widget.style || _scaler != scaler) {
      _forgetGlyphs();
      _style = widget.style;
      _scaler = scaler;
    }
    final text = widget.text;
    final painter = _RollPainter(
      text: text,
      roll: _roll,
      standing: () => _standing(text),
      glyph: _glyph,
      style: widget.style,
      scaler: scaler,
    );
    return Semantics(
      label: text,
      child: RepaintBoundary(
        child: CustomPaint(size: painter.size, painter: painter),
      ),
    );
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter({
    required this.text,
    required Animation<double> roll,
    required this.standing,
    required this.glyph,
    required this.style,
    required this.scaler,
  }) : super(repaint: roll);

  final String text;

  /// Where each digit stands now, the last one first.
  final List<double> Function() standing;
  final TextPainter Function(String character, {required bool quiet}) glyph;
  final TextStyle style;
  final TextScaler scaler;

  late final _characters = text.split('');
  late final _point = text.contains('.') ? text.indexOf('.') : text.length;

  Size get size => Size(
    [
      for (final (index, character) in _characters.indexed)
        glyph(character, quiet: index >= _point).width,
    ].fold(0, (sum, width) => sum + width),
    glyph('0', quiet: false).height,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    final turns = standing();
    var x = 0.0;
    var left = turns.length;
    for (final (index, character) in _characters.indexed) {
      final quiet = index >= _point;
      final mark = glyph(character, quiet: quiet);
      if (int.tryParse(character) == null) {
        mark.paint(canvas, Offset(x, 0));
      } else {
        final turn = turns[--left];
        final digit = turn.floor();
        final past = turn - digit;
        glyph(
          '$digit',
          quiet: quiet,
        ).paint(canvas, Offset(x, -past * size.height));
        if (past > 0) {
          glyph(
            '${digit + 1}',
            quiet: quiet,
          ).paint(canvas, Offset(x, (1 - past) * size.height));
        }
      }
      x += mark.width;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RollPainter old) =>
      old.text != text || old.style != style || old.scaler != scaler;
}
