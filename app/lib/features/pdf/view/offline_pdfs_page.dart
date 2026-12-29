import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/empty_page.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/core/data/database.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/features/pdf/view/pdf_page.dart';
import 'package:lanka_radar/features/pdf/widgets/save_button.dart';

/// The PDFs kept on the phone, the last opened first: how much space they
/// take, each one (saved ones marked), and a way to clear those not saved.
class OfflinePdfsPage extends StatelessWidget {
  const OfflinePdfsPage({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (context) => const OfflinePdfsPage());

  @override
  Widget build(BuildContext context) {
    final store = context.read<PdfStore>();
    return StreamBuilder<List<PdfRow>>(
      stream: store.watch(),
      builder: (context, snapshot) {
        final pdfs = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Offline PDFs'),
            actions: [
              if (pdfs != null && pdfs.any((pdf) => !pdf.saved))
                TextButton(
                  onPressed: () => unawaited(store.clear()),
                  child: const Text('Clear'),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: switch (pdfs) {
            null => const SizedBox.shrink(),
            [] => const EmptyPage(
              icon: AppIcons.pdf,
              title: 'No PDFs yet',
              hint: 'The ones you open are kept here, to read offline.',
            ),
            final pdfs => _PdfList(pdfs),
          },
        );
      },
    );
  }
}

class _PdfList extends StatelessWidget {
  const _PdfList(this.pdfs);

  final List<PdfRow> pdfs;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverToBoxAdapter(
        child: Heading(
          pdfs.length == 1 ? '1 PDF' : '${pdfs.length} PDFs',
          note: fileSize(pdfs.fold(0, (sum, pdf) => sum + pdf.bytes)),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 28),
        sliver: SliverList.builder(
          itemCount: pdfs.length,
          itemBuilder: (context, index) => _PdfTile(pdfs[index]),
        ),
      ),
    ],
  );
}

class _PdfTile extends StatelessWidget {
  const _PdfTile(this.pdf);

  final PdfRow pdf;

  @override
  Widget build(BuildContext context) {
    final opened = cardDate(pdf.openedAt, today: DateTime.now());
    return Row(
      children: [
        Expanded(
          child: EntryRow(
            icon: AppIcons.pdf,
            title: pdf.title,
            detail: 'Opened $opened, ${fileSize(pdf.bytes)}',
            onTap: () => Navigator.of(
              context,
            ).push(PdfPage.route(pdf.url, title: pdf.title)),
          ),
        ),
        SaveButton(
          saved: pdf.saved,
          onPressed: () => unawaited(
            context.read<PdfStore>().setSaved(pdf.url, saved: !pdf.saved),
          ),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}
