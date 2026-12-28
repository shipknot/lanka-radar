import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The tabs' pages, one of them on screen. A page is first built when its tab
/// is, so opening the app builds one page instead of all, and it is kept from
/// then on. A hidden page sleeps: its animations rest, and what it builds with
/// [WhileShown] waits.
class TabPages extends StatefulWidget {
  const TabPages({required this.index, required this.pages, super.key});

  final int index;
  final List<Widget> pages;

  @override
  State<TabPages> createState() => _TabPagesState();
}

class _TabPagesState extends State<TabPages> {
  late final _seen = {widget.index};

  @override
  void didUpdateWidget(TabPages old) {
    super.didUpdateWidget(old);
    _seen.add(widget.index);
  }

  @override
  Widget build(BuildContext context) => IndexedStack(
    index: widget.index,
    children: [
      for (final (index, page) in widget.pages.indexed)
        TickerMode(
          enabled: index == widget.index,
          child: _seen.contains(index) ? page : const SizedBox.shrink(),
        ),
    ],
  );
}

/// Builds from a cubit's state while it is on screen. On a hidden tab, or
/// under another page, changes wait and it catches up when it is seen again;
/// coming back to an unchanged state builds nothing.
class WhileShown<C extends StateStreamable<S>, S> extends StatefulWidget {
  const WhileShown({required this.builder, this.buildWhen, super.key});

  final BlocWidgetBuilder<S> builder;

  /// Whether a change matters to this page; every change does without it.
  final BlocBuilderCondition<S>? buildWhen;

  @override
  State<WhileShown<C, S>> createState() => _WhileShownState<C, S>();
}

class _WhileShownState<C extends StateStreamable<S>, S>
    extends State<WhileShown<C, S>> {
  late final C _cubit = context.read<C>();
  late S _state = _cubit.state;
  late final StreamSubscription<S> _changes;
  bool _shown = true;

  /// Kept while nothing it shows has changed, so Flutter skips it.
  Widget? _page;

  @override
  void initState() {
    super.initState();
    _changes = _cubit.stream.listen((_) {
      if (_shown && _takeState()) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shown = TickerMode.valuesOf(context).enabled;
    if (_shown) {
      _takeState();
    }
  }

  @override
  void didUpdateWidget(WhileShown<C, S> old) {
    super.didUpdateWidget(old);
    _page = null;
  }

  /// Takes the cubit's state; true if the page has to be built again.
  bool _takeState() {
    final now = _cubit.state;
    if (now == _state || !(widget.buildWhen?.call(_state, now) ?? true)) {
      return false;
    }
    _state = now;
    _page = null;
    return true;
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _page ??= Builder(builder: (context) => widget.builder(context, _state));
}
