import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/share.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/alerts/weekly_alerts.dart';
import 'package:lanka_radar/core/calendar.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/format/card_lines.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/headlines.dart';
import 'package:lanka_radar/core/format/share_texts.dart';
import 'package:lanka_radar/core/links.dart';
import 'package:lanka_radar/features/item/widgets/closing_ring.dart';
import 'package:lanka_radar/features/item/widgets/notice_facts.dart';
import 'package:lanka_radar/features/item/widgets/notice_prices.dart';
import 'package:lanka_radar/features/item/widgets/topic_look.dart';
import 'package:lanka_radar/features/pdf/view/pdf_page.dart';

/// One notice: what it is in plain words, its official titles, who published it
/// and when, how long is left to apply, the prices it sets, and its papers. The
/// PDFs open in the app (a weekly gazette notice's English one at its page), the
/// official page and a price list's image in the browser.
class ItemPage extends StatelessWidget {
  const ItemPage({
    required this.item,
    this.open = openExternally,
    this.addToCalendar = addToPhoneCalendar,
    super.key,
  });

  static Route<void> route(FeedItem item) =>
      MaterialPageRoute(builder: (context) => ItemPage(item: item));

  final FeedItem item;
  final OpenLink open;
  final AddToCalendar addToCalendar;

  /// The item's buttons in order: the English and Tamil PDFs (the Sinhala one
  /// only when it is the only PDF) and a price-list image, with their links.
  static List<(String, String)> buttonsFor(FeedItem item) {
    final links = item.links;
    final english = links['pdf_en'];
    final tamil = links['pdf_ta'];
    final sinhala = links['pdf_si'];
    final image = links['image'];
    return [
      if (english != null) ('English PDF', english),
      if (tamil != null) ('Tamil PDF', tamil),
      if (sinhala != null && english == null && tamil == null)
        ('Sinhala PDF', sinhala),
      if (image != null) ('Price list', image),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final buttons = buttonsFor(item);
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Share',
            icon: const Icon(AppIcons.share),
            onPressed: () => shareText(context, noticeShare(item)),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _Titles(item: item),
          NoticeFacts(item: item, today: today),
          if (item.closes case final closes?
              when daysBetween(today, closes) >= 0)
            _ApplyPanel(
              item: item,
              closes: closes,
              today: today,
              onAdd: () => unawaited(_addToCalendar(context, closes)),
            ),
          if (item.keyNumbers.isNotEmpty) NoticePrices(item: item),
          if (buttons.isNotEmpty)
            _Papers(
              buttons: buttons,
              onOpen: (label, link) => _openPaper(context, label, link),
            ),
          if (item.links['page'] case final page?)
            SourceLink(
              'Official page',
              onTap: () => unawaited(_open(context, page)),
            ),
          if (isGasList(item)) DistrictPrices(table: GasTable.of(item)),
        ],
      ),
    );
  }

  void _openPaper(BuildContext context, String label, String link) {
    if (!label.endsWith('PDF')) {
      unawaited(_open(context, link));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        PdfPage.route(
          link,
          title: '${cardTitle(item)} ($label)',
          page: link == item.links['pdf_en'] ? pageOf(item) : 1,
          open: open,
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, String link) async {
    var opened = false;
    try {
      opened = await open(Uri.parse(link));
    } on Exception {
      opened = false;
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Couldn't open the link")));
    }
  }

  Future<void> _addToCalendar(BuildContext context, DateTime closes) async {
    final messenger = ScaffoldMessenger.of(context);
    final added = await addToCalendar(
      CalendarEvent(
        title: 'Applications close: ${cardTitle(item)}',
        first: closes,
        last: closes,
        description: item.issuer,
      ),
    );
    if (!added) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No calendar app found')),
      );
    }
  }
}

/// What kind of notice it is and what it says in plain words, then the official
/// title and the Tamil one.
class _Titles extends StatelessWidget {
  const _Titles({required this.item});

  final FeedItem item;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final look = TopicLook.of(item);
    final title = cardTitle(item);
    final official = displayHeadline(item);
    final body = AppText.row(
      context,
    ).copyWith(fontSize: 15, fontWeight: FontWeight.w400, height: 1.4);
    return Padding(
      padding: const EdgeInsets.fromLTRB(pageMargin, 4, pageMargin, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RoundIcon(look.icon),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  look.label,
                  style: AppText.detail(context).copyWith(fontSize: 14.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              title,
              // Large as it is, it needn't double for a long word to still fit.
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.5),
              style: AppText.row(context).copyWith(
                fontSize: 25,
                fontWeight: FontWeight.w600,
                height: 1.2,
                letterSpacing: -0.4,
              ),
            ),
          ),
          if (official.toLowerCase() != title.toLowerCase()) ...[
            const SizedBox(height: 10),
            Text(official, style: body),
          ],
          if (tamilUnderHeadline(item) case final tamil?) ...[
            const SizedBox(height: 8),
            Text(tamil, style: body.copyWith(color: colors.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}

/// How long is left to apply, and by when.
class _ApplyPanel extends StatelessWidget {
  const _ApplyPanel({
    required this.item,
    required this.closes,
    required this.today,
    required this.onAdd,
  });

  final FeedItem item;
  final DateTime closes;
  final DateTime today;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Panel(
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Row(
        children: [
          ClosingRing(published: item.published, closes: closes, today: today),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  applyBy(closes, today: today),
                  style: AppText.row(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.tertiary,
                  ),
                ),
                TextButton.icon(
                  onPressed: onAdd,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsetsDirectional.only(end: 12),
                  ),
                  icon: const Icon(AppIcons.addToCalendar, size: 20),
                  label: const Text('Add to calendar'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The official papers, side by side while there is room.
class _Papers extends StatelessWidget {
  const _Papers({required this.buttons, required this.onOpen});

  final List<(String, String)> buttons;
  final void Function(String label, String link) onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final children = [
      for (final (index, (label, link)) in buttons.indexed)
        FilledButton(
          onPressed: () => onOpen(label, link),
          style: index == 0
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: colors.surfaceContainerHigh,
                  foregroundColor: colors.onSurface,
                ),
          child: Text(label, textAlign: TextAlign.center),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(pageMargin, 20, pageMargin, 6),
      child: MediaQuery.textScalerOf(context).scale(10) > 13
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: children,
            )
          : Row(
              spacing: 10,
              children: [
                for (final button in children) Expanded(child: button),
              ],
            ),
    );
  }
}
