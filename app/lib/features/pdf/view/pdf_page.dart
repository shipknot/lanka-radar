import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/empty_page.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/format/numbers.dart';
import 'package:lanka_radar/core/links.dart';
import 'package:lanka_radar/core/pdf_store.dart';
import 'package:lanka_radar/core/sharing.dart';
import 'package:lanka_radar/features/pdf/widgets/save_button.dart';
import 'package:pdfrx/pdfrx.dart';

/// An official PDF in the app, from the copy kept on the phone (downloaded and
/// kept the first time). It can be saved, so it is always kept, shared, or
/// opened in the browser.
class PdfPage extends StatefulWidget {
  const PdfPage({
    required this.url,
    required this.title,
    this.page = 1,
    this.open = openExternally,
    super.key,
  });

  static Route<void> route(
    String url, {
    required String title,
    int page = 1,
    OpenLink open = openExternally,
  }) => MaterialPageRoute(
    builder: (context) =>
        PdfPage(url: url, title: title, page: page, open: open),
  );

  final String url;
  final String title;

  /// The page it opens at, such as a weekly gazette notice's.
  final int page;
  final OpenLink open;

  @override
  State<PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<PdfPage> {
  late Future<File> _file;

  /// The bytes downloaded so far, and how many there will be when known.
  final _arrived = ValueNotifier<(int, int?)>((0, null));
  bool? _saved;

  @override
  void initState() {
    super.initState();
    _file = _load();
  }

  @override
  void dispose() {
    _arrived.dispose();
    super.dispose();
  }

  void _tryAgain() {
    _arrived.value = (0, null);
    setState(() {
      _file = _load();
    });
  }

  Future<File> _load() async {
    final store = context.read<PdfStore>();
    // Gets ready while the file comes.
    final reader = pdfrxFlutterInitialize()..ignore();
    final file = await store.open(
      widget.url,
      title: widget.title,
      onProgress: (bytes, of) {
        if (mounted) {
          _arrived.value = (bytes, of);
        }
      },
    );
    await reader;
    final saved = await store.isSaved(widget.url);
    if (mounted) {
      setState(() => _saved = saved);
    }
    return file;
  }

  Future<void> _toggleSaved() async {
    final saved = !(_saved ?? false);
    await context.read<PdfStore>().setSaved(widget.url, saved: saved);
    if (mounted) {
      setState(() => _saved = saved);
    }
  }

  Future<void> _openInBrowser() async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await widget.open(Uri.parse(widget.url));
    } on Exception {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't open the link")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return Scaffold(
      appBar: AppBar(
        // Smaller than a screen's name: a document's title is a sentence.
        title: Text(
          widget.title,
          style: AppText.heading(context),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (saved != null)
            SaveButton(
              saved: saved,
              style: roundButton(context),
              onPressed: () => unawaited(_toggleSaved()),
            ),
          PopupMenuButton<void Function()>(
            style: roundButton(context),
            tooltip: 'More',
            icon: const Icon(AppIcons.more),
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              if (saved != null)
                PopupMenuItem(
                  value: () => unawaited(_share()),
                  child: const Text('Share'),
                ),
              PopupMenuItem(
                value: () => unawaited(_openInBrowser()),
                child: const Text('Open in the browser'),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<File>(
        future: _file,
        builder: (context, snapshot) {
          // Trying again, the snapshot holds the last failure until it ends.
          if (snapshot.connectionState != ConnectionState.done) {
            return _Arriving(arrived: _arrived);
          }
          final file = snapshot.data;
          if (file == null) {
            return EmptyPage(
              icon: AppIcons.warning,
              title: "Couldn't download it",
              hint: "No internet, or the site isn't answering.",
              actions: [
                FilledButton(
                  onPressed: _tryAgain,
                  child: const Text('Try again'),
                ),
                TextButton(
                  onPressed: () => unawaited(_openInBrowser()),
                  child: const Text(
                    'Open in the browser',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            );
          }
          return PdfViewer.file(
            file.path,
            initialPageNumber: widget.page,
            params: PdfViewerParams(
              backgroundColor: Theme.of(
                context,
              ).colorScheme.surfaceContainerHigh,
              pageDropShadow: null,
            ),
          );
        },
      ),
    );
  }

  Future<void> _share() async {
    final file = await _file;
    if (mounted) {
      await context.read<Sharing>().shareFile(file.path, title: widget.title);
    }
  }
}

/// A download's progress: a ring that fills when its size is known, and how
/// much has come.
class _Arriving extends StatelessWidget {
  const _Arriving({required this.arrived});

  final ValueListenable<(int, int?)> arrived;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ValueListenableBuilder(
        valueListenable: arrived,
        builder: (context, arrived, _) {
          final (bytes, of) = arrived;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  const RoundIcon(AppIcons.pdf, size: 64, iconSize: 32),
                  SizedBox.square(
                    dimension: 78,
                    child: CircularProgressIndicator(
                      value: of == null || bytes == 0 ? null : bytes / of,
                      strokeWidth: 3,
                      strokeCap: StrokeCap.round,
                      backgroundColor: colors.surfaceContainerHigh,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                switch (arrived) {
                  (0, _) => '',
                  (final bytes, null) => fileSize(bytes),
                  (final bytes, final of?) =>
                    '${fileSize(bytes)} of ${fileSize(of)}',
                },
                style: AppText.detail(
                  context,
                ).copyWith(fontSize: 14.3, fontFeatures: tabular),
              ),
            ],
          );
        },
      ),
    );
  }
}
