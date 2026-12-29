import 'package:flutter/widgets.dart';

/// The app's icons: Phosphor (phosphoricons.com, MIT), from its own font
/// files. Outlines for what can be tapped, filled for the tab on show, two
/// tones beside things. A release build keeps only the glyphs named here.
abstract final class AppIcons {
  static const _outline = 'Phosphor';
  static const _filled = 'Phosphor Fill';
  static const _twoTone = 'Phosphor Duotone';

  static const house = IconData(0xe2c2, fontFamily: _outline);
  static const tag = IconData(0xe478, fontFamily: _outline);
  static const newspaper = IconData(0xe344, fontFamily: _outline);
  static const calendar = IconData(0xe10a, fontFamily: _outline);
  static const lightning = IconData(0xe2de, fontFamily: _outline);

  static const houseFilled = IconData(0xe2c2, fontFamily: _filled);
  static const tagFilled = IconData(0xe478, fontFamily: _filled);
  static const newspaperFilled = IconData(0xe344, fontFamily: _filled);
  static const calendarFilled = IconData(0xe10a, fontFamily: _filled);
  static const lightningFilled = IconData(0xe2de, fontFamily: _filled);
  static const homePlace = IconData(0xe2c2, fontFamily: _filled);
  static const workPlace = IconData(0xe0ee, fontFamily: _filled);
  static const schoolPlace = IconData(0xe62c, fontFamily: _filled);
  static const familyPlace = IconData(0xe68e, fontFamily: _filled);
  static const otherPlace = IconData(0xe316, fontFamily: _filled);

  static const search = IconData(0xe30c, fontFamily: _outline);
  static const more = IconData(0xe208, fontFamily: _outline);
  static const back = IconData(
    0xe058,
    fontFamily: _outline,
    matchTextDirection: true,
  );
  static const down = IconData(0xe136, fontFamily: _outline);
  static const next = IconData(
    0xe13a,
    fontFamily: _outline,
    matchTextDirection: true,
  );
  static const place = IconData(0xe316, fontFamily: _outline);
  static const check = IconData(0xe182, fontFamily: _outline);
  static const leave = IconData(0xe092, fontFamily: _outline);
  static const phone = IconData(0xe3b8, fontFamily: _outline);
  static const previous = IconData(
    0xe138,
    fontFamily: _outline,
    matchTextDirection: true,
  );
  static const add = IconData(0xe3d4, fontFamily: _outline);
  static const close = IconData(0xe4f6, fontFamily: _outline);
  static const share = IconData(0xe408, fontFamily: _outline);
  static const remove = IconData(0xe4a6, fontFamily: _outline);
  static const edit = IconData(0xe3b4, fontFamily: _outline);
  static const locate = IconData(0xe1d8, fontFamily: _outline);
  static const map = IconData(0xe31a, fontFamily: _outline);
  static const info = IconData(0xe2ce, fontFamily: _outline);
  static const recent = IconData(0xe1a0, fontFamily: _outline);
  static const addToCalendar = IconData(0xe714, fontFamily: _outline);
  static const clock = IconData(0xe19a, fontFamily: _outline);
  static const keyboard = IconData(0xe2d8, fontFamily: _outline);
  static const save = IconData(0xe0ea, fontFamily: _outline);
  static const saved = IconData(0xe0ea, fontFamily: _filled);
  static const sliders = IconData(0xe434, fontFamily: _outline);
  static const bell = IconData(0xe0ce, fontFamily: _outline);
  static const pdfFile = IconData(0xe702, fontFamily: _outline);
  static const broadcast = IconData(0xe0f2, fontFamily: _outline);

  static const fuel = TwoTone(
    IconData(0xe768, fontFamily: _twoTone),
    IconData(0xe769, fontFamily: _twoTone),
  );
  static const kerosene = TwoTone(
    IconData(0xe242, fontFamily: _twoTone),
    IconData(0xe243, fontFamily: _twoTone),
  );
  static const dollar = TwoTone(
    IconData(0xe550, fontFamily: _twoTone),
    IconData(0xe551, fontFamily: _twoTone),
  );
  static const gas = TwoTone(
    IconData(0xe764, fontFamily: _twoTone),
    IconData(0xe765, fontFamily: _twoTone),
  );
  static const carrot = TwoTone(
    IconData(0xed38, fontFamily: _twoTone),
    IconData(0xed39, fontFamily: _twoTone),
  );
  static const plant = TwoTone(
    IconData(0xebae, fontFamily: _twoTone),
    IconData(0xebaf, fontFamily: _twoTone),
  );
  static const pepper = TwoTone(
    IconData(0xe94a, fontFamily: _twoTone),
    IconData(0xe94b, fontFamily: _twoTone),
  );
  static const fruit = TwoTone(
    IconData(0xee40, fontFamily: _twoTone),
    IconData(0xee41, fontFamily: _twoTone),
  );
  static const grains = TwoTone(
    IconData(0xec68, fontFamily: _twoTone),
    IconData(0xec69, fontFamily: _twoTone),
  );
  static const fish = TwoTone(
    IconData(0xe728, fontFamily: _twoTone),
    IconData(0xe729, fontFamily: _twoTone),
  );
  static const egg = TwoTone(
    IconData(0xe812, fontFamily: _twoTone),
    IconData(0xe813, fontFamily: _twoTone),
  );
  static const palm = TwoTone(
    IconData(0xe91a, fontFamily: _twoTone),
    IconData(0xe91b, fontFamily: _twoTone),
  );
  static const basket = TwoTone(
    IconData(0xe964, fontFamily: _twoTone),
    IconData(0xe965, fontFamily: _twoTone),
  );
  static const package = TwoTone(
    IconData(0xe390, fontFamily: _twoTone),
    IconData(0xe391, fontFamily: _twoTone),
  );
  static const gavel = TwoTone(
    IconData(0xea32, fontFamily: _twoTone),
    IconData(0xea33, fontFamily: _twoTone),
  );
  static const scroll = TwoTone(
    IconData(0xeb7a, fontFamily: _twoTone),
    IconData(0xeb7b, fontFamily: _twoTone),
  );
  static const jobs = TwoTone(
    IconData(0xe0ee, fontFamily: _twoTone),
    IconData(0xe0ef, fontFamily: _twoTone),
  );
  static const exams = TwoTone(
    IconData(0xe62c, fontFamily: _twoTone),
    IconData(0xe62d, fontFamily: _twoTone),
  );
  static const sun = TwoTone(
    IconData(0xe472, fontFamily: _twoTone),
    IconData(0xe473, fontFamily: _twoTone),
  );
  static const moon = TwoTone(
    IconData(0xe330, fontFamily: _twoTone),
    IconData(0xe331, fontFamily: _twoTone),
  );
  static const receipt = TwoTone(
    IconData(0xe3ec, fontFamily: _twoTone),
    IconData(0xe3f1, fontFamily: _twoTone),
  );
  static const scales = TwoTone(
    IconData(0xe750, fontFamily: _twoTone),
    IconData(0xe751, fontFamily: _twoTone),
  );
  static const bank = TwoTone(
    IconData(0xe0b4, fontFamily: _twoTone),
    IconData(0xe0b5, fontFamily: _twoTone),
  );
  static const priceTag = TwoTone(
    IconData(0xe478, fontFamily: _twoTone),
    IconData(0xe479, fontFamily: _twoTone),
  );
  static const power = TwoTone(
    IconData(0xe2de, fontFamily: _twoTone),
    IconData(0xe2df, fontFamily: _twoTone),
  );
  static const powerOff = TwoTone(
    IconData(0xe2e0, fontFamily: _twoTone),
    IconData(0xe2e1, fontFamily: _twoTone),
  );
  static const trees = TwoTone(
    IconData(0xe6da, fontFamily: _twoTone),
    IconData(0xe6db, fontFamily: _twoTone),
  );
  static const repairs = TwoTone(
    IconData(0xe5d4, fontFamily: _twoTone),
    IconData(0xe5d5, fontFamily: _twoTone),
  );
  static const home = TwoTone(
    IconData(0xe2c2, fontFamily: _twoTone),
    IconData(0xe2c3, fontFamily: _twoTone),
  );
  static const family = TwoTone(
    IconData(0xe68e, fontFamily: _twoTone),
    IconData(0xe68f, fontFamily: _twoTone),
  );
  static const myLocation = TwoTone(
    IconData(0xe1d8, fontFamily: _twoTone),
    IconData(0xe1d9, fontFamily: _twoTone),
  );
  static const mapSheet = TwoTone(
    IconData(0xe31a, fontFamily: _twoTone),
    IconData(0xe31b, fontFamily: _twoTone),
  );
  static const mapPin = TwoTone(
    IconData(0xe316, fontFamily: _twoTone),
    IconData(0xe317, fontFamily: _twoTone),
  );
  static const alerts = TwoTone(
    IconData(0xe0ce, fontFamily: _twoTone),
    IconData(0xe0cf, fontFamily: _twoTone),
  );
  static const pdf = TwoTone(
    IconData(0xe702, fontFamily: _twoTone),
    IconData(0xe703, fontFamily: _twoTone),
  );
  static const days = TwoTone(
    IconData(0xe10a, fontFamily: _twoTone),
    IconData(0xe10b, fontFamily: _twoTone),
  );
  static const hours = TwoTone(
    IconData(0xe19a, fontFamily: _twoTone),
    IconData(0xe19b, fontFamily: _twoTone),
  );
  static const site = TwoTone(
    IconData(0xe288, fontFamily: _twoTone),
    IconData(0xe289, fontFamily: _twoTone),
  );
  static const warning = TwoTone(
    IconData(0xe4e0, fontFamily: _twoTone),
    IconData(0xe4e1, fontFamily: _twoTone),
  );
  static const news = TwoTone(
    IconData(0xe344, fontFamily: _twoTone),
    IconData(0xe345, fontFamily: _twoTone),
  );
  static const nothingFound = TwoTone(
    IconData(0xe30c, fontFamily: _twoTone),
    IconData(0xe30d, fontFamily: _twoTone),
  );
  static const alertsOff = TwoTone(
    IconData(0xe0d4, fontFamily: _twoTone),
    IconData(0xe0d5, fontFamily: _twoTone),
  );
  static const reminders = TwoTone(
    IconData(0xe006, fontFamily: _twoTone),
    IconData(0xe007, fontFamily: _twoTone),
  );
  static const night = TwoTone(
    IconData(0xe58e, fontFamily: _twoTone),
    IconData(0xe58f, fontFamily: _twoTone),
  );
  static const battery = TwoTone(
    IconData(0xe0c2, fontFamily: _twoTone),
    IconData(0xe0c3, fontFamily: _twoTone),
  );
  static const paused = TwoTone(
    IconData(0xe39e, fontFamily: _twoTone),
    IconData(0xe39f, fontFamily: _twoTone),
  );
  static const code = TwoTone(
    IconData(0xe1bc, fontFamily: _twoTone),
    IconData(0xe1bd, fontFamily: _twoTone),
  );
  static const privacy = TwoTone(
    IconData(0xe40c, fontFamily: _twoTone),
    IconData(0xe40f, fontFamily: _twoTone),
  );
  static const licenses = TwoTone(
    IconData(0xe23a, fontFamily: _twoTone),
    IconData(0xe23b, fontFamily: _twoTone),
  );
}

/// An icon in two tones of one colour: Phosphor draws it as two glyphs, the
/// shape's [tint] under its [lines].
@immutable
final class TwoTone {
  const TwoTone(this.tint, this.lines);

  final IconData tint;
  final IconData lines;
}

class TwoToneIcon extends StatelessWidget {
  const TwoToneIcon(this.icon, {this.size = 21, this.color, super.key});

  final TwoTone icon;
  final double size;

  /// The icon theme's colour without one.
  final Color? color;

  /// How strong the tint is, as Phosphor draws it.
  static const _tint = 0.2;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ?? IconTheme.of(context).color ?? const Color(0xFF000000);
    return Stack(
      children: [
        Icon(
          icon.tint,
          size: size,
          color: color.withValues(alpha: color.a * _tint),
        ),
        Icon(icon.lines, size: size, color: color),
      ],
    );
  }
}
