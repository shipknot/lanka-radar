import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/theme.dart';

// The pieces the redesigned screens are made of. They run edge to edge and
// bring their own margins, [pageMargin] from the sides for text.

const pageMargin = 20.0;

/// A round button of the top bar.
ButtonStyle roundButton(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return IconButton.styleFrom(
    backgroundColor: colors.surfaceContainerLowest,
    foregroundColor: colors.onSurfaceVariant,
    iconSize: 20,
    fixedSize: const Size.square(40),
    padding: EdgeInsets.zero,
  );
}

/// The name of a group of rows, or a [pick] in its place, with a quiet note
/// beside it.
class Heading extends StatelessWidget {
  const Heading(this.text, {this.note, this.quiet = false, super.key})
    : pick = null;

  /// What the rows are shown for in place of a name.
  const Heading.pick(Widget this.pick, {this.note, super.key})
    : text = '',
      quiet = false;

  final String text;
  final Widget? pick;
  final String? note;

  /// For a group within a page's list, such as "Vegetables".
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final heading = AppText.heading(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(pageMargin, quiet ? 14 : 8, pageMargin, 5),
      // The note goes under it when large text leaves no room beside it.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: pick == null
            ? WrapCrossAlignment.end
            : WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 2,
        children: [
          pick ??
              Semantics(
                header: true,
                child: Text(
                  text,
                  style: quiet
                      ? heading.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: colors.onSurfaceVariant,
                        )
                      : heading,
                ),
              ),
          if (note case final note?)
            Text(note, style: AppText.detail(context).copyWith(fontSize: 13.5)),
        ],
      ),
    );
  }
}

/// A name with a quiet [detail] beside it, or under it when large text leaves no
/// room.
class NameLine extends StatelessWidget {
  const NameLine(
    this.name, {
    this.detail,
    this.size = 16,
    this.detailSize = 13,
    super.key,
  });

  final String name;
  final String? detail;
  final double size;
  final double detailSize;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 8,
      children: [
        Text(
          name,
          style: AppText.row(context).copyWith(fontSize: size),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (detail case final detail?)
          Padding(
            // Up to the name's baseline.
            padding: EdgeInsets.only(
              bottom: 0.26 * (scaler.scale(size) - scaler.scale(detailSize)),
            ),
            child: Text(
              detail,
              style: AppText.detail(context).copyWith(fontSize: detailSize),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

/// An icon in two tones on a round ground.
class RoundIcon extends StatelessWidget {
  const RoundIcon(this.icon, {this.size = 38, this.iconSize = 21, super.key});

  final TwoTone icon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        shape: BoxShape.circle,
      ),
      child: TwoToneIcon(icon, size: iconSize, color: colors.primary),
    );
  }
}

/// The place prices are shown for; a tap picks another.
class PlacePill extends StatelessWidget {
  const PlacePill({required this.place, required this.onTap, super.key});

  final String place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: Material(
        color: colors.surfaceContainerLowest,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 8, 12, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(AppIcons.place, size: 15, color: colors.primary),
                const SizedBox(width: 6),
                Text(
                  place,
                  style: AppText.row(context).copyWith(fontSize: 14.5),
                ),
                const SizedBox(width: 6),
                Icon(AppIcons.down, size: 12, color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A sentence or two that a page needs said, with [icon] for what a tap does.
class Note extends StatelessWidget {
  const Note(this.text, {this.icon, this.onTap, super.key});

  final String text;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Material(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: AppText.detail(
                      context,
                    ).copyWith(fontSize: 14.3, height: 1.35),
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 14),
                  Icon(icon, size: 20, color: colors.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row that opens a list of its own.
class OpenRow extends StatelessWidget {
  const OpenRow({
    required this.icon,
    required this.name,
    required this.detail,
    required this.onTap,
    super.key,
  });

  final TwoTone icon;
  final String name;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: pageMargin,
            vertical: 10,
          ),
          child: Row(
            children: [
              RoundIcon(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: AppText.row(context)),
                    Text(detail, style: AppText.detail(context)),
                  ],
                ),
              ),
              Icon(AppIcons.next, size: 16, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// A way to the page the prices come from.
class SourceLink extends StatelessWidget {
  const SourceLink(this.text, {required this.onTap, super.key});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: pageMargin),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    text,
                    style: AppText.detail(context).copyWith(fontSize: 14.3),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(AppIcons.leave, size: 14, color: colors.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Orange for a price going up, teal for one going down, quiet for one that
/// stayed or was never compared.
Color moveColor(BuildContext context, double? change) {
  final colors = Theme.of(context).colorScheme;
  return switch (change) {
    null || 0 => colors.onSurfaceVariant,
    > 0 => colors.tertiary,
    _ => colors.primary,
  };
}

/// How a price moved, on a tint of its colour: a triangle for the way it went,
/// and [text] for how much and since when.
class MoveChip extends StatelessWidget {
  const MoveChip({required this.change, required this.text, super.key});

  final double? change;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = moveColor(context, change);
    final way = switch (change) {
      null || 0 => null,
      > 0 => 'up',
      _ => 'down',
    };
    return Semantics(
      label: way == null ? text : '$way $text',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: ShapeDecoration(
          color: color.withValues(alpha: 0.13),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (way != null) ...[
              CustomPaint(
                size: const Size(10, 9),
                painter: _TrianglePainter(up: way == 'up', color: color),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              text,
              style: AppText.value(
                context,
              ).copyWith(fontSize: 14, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  const _TrianglePainter({required this.up, required this.color});

  final bool up;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(:width, :height) = size;
    canvas.drawPath(
      Path()
        ..moveTo(0, up ? height : 0)
        ..lineTo(width, up ? height : 0)
        ..lineTo(width / 2, up ? 0 : height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TrianglePainter old) =>
      old.up != up || old.color != color;
}
