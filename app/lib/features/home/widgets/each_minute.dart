import 'dart:async';

import 'package:flutter/widgets.dart';

/// Builds again as each minute begins, for a time that counts up or down. On a
/// hidden tab it waits, and catches up when the tab is shown.
class EachMinute extends StatefulWidget {
  const EachMinute({required this.builder, this.now = DateTime.now, super.key});

  /// Given the minute that has begun, so that what is counted from it adds up
  /// with the phone's clock.
  final Widget Function(BuildContext context, DateTime minute) builder;
  final DateTime Function() now;

  @override
  State<EachMinute> createState() => _EachMinuteState();
}

class _EachMinuteState extends State<EachMinute> {
  late final AppLifecycleListener _lifecycle;
  Timer? _next;
  bool _shown = true;

  @override
  void initState() {
    super.initState();
    // Timers stand still while the phone sleeps.
    _lifecycle = AppLifecycleListener(onShow: _tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shown = TickerMode.valuesOf(context).enabled;
    _wait();
  }

  void _tick() {
    if (_shown) {
      setState(_wait);
    }
  }

  void _wait() {
    _next?.cancel();
    _next = _shown
        ? Timer(Duration(seconds: 60 - widget.now().second), _tick)
        : null;
  }

  @override
  void dispose() {
    _next?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    return widget.builder(
      context,
      DateTime(now.year, now.month, now.day, now.hour, now.minute),
    );
  }
}
