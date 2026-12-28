import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/theme.dart';

/// Asks for a place from a list, the one shown now ticked. With [prices] each
/// has its price beside it, under what they are for ([title]). Null when it was
/// closed, or the same place picked again.
Future<String?> pickPlace(
  BuildContext context, {
  required List<String> places,
  required String chosen,
  String? title,
  Map<String, String> prices = const {},
}) async {
  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (context) =>
        _Places(places: places, chosen: chosen, title: title, prices: prices),
  );
  return picked == chosen ? null : picked;
}

class _Places extends StatelessWidget {
  const _Places({
    required this.places,
    required this.chosen,
    required this.title,
    required this.prices,
  });

  final List<String> places;
  final String chosen;
  final String? title;
  final Map<String, String> prices;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.62,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.only(
          bottom: 8 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          if (title case final title?)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Text(title, style: AppText.heading(context)),
            ),
          for (final place in places)
            MergeSemantics(
              child: ListTile(
                minTileHeight: 50,
                minVerticalPadding: 4,
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Text(place, style: AppText.row(context)),
                selected: place == chosen,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    if (prices[place] case final price?)
                      Text(
                        price,
                        style: AppText.value(
                          context,
                        ).copyWith(color: colors.onSurface),
                      ),
                    SizedBox(
                      width: 20,
                      child: place == chosen
                          ? Icon(
                              AppIcons.check,
                              size: 20,
                              color: colors.primary,
                            )
                          : null,
                    ),
                  ],
                ),
                onTap: () => Navigator.of(context).pop(place),
              ),
            ),
        ],
      ),
    );
  }
}
