import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/shown.dart';
import 'package:lanka_radar/core/calendar.dart';
import 'package:lanka_radar/core/data/feed_item.dart';
import 'package:lanka_radar/core/format/dates.dart';
import 'package:lanka_radar/features/dates/cubit/dates_cubit.dart';
import 'package:lanka_radar/features/dates/dates_book.dart';
import 'package:lanka_radar/features/dates/view/month_page.dart';
import 'package:lanka_radar/features/dates/view/year_page.dart';
import 'package:lanka_radar/features/dates/widgets/date_sheet.dart';
import 'package:lanka_radar/features/dates/widgets/growth.dart';
import 'package:lanka_radar/features/home/cubit/home_cubit.dart';
import 'package:lanka_radar/features/home/widgets/each_minute.dart';

/// Dates: a whole year on one screen, its holidays and long weekends marked;
/// or, with a month tapped, that month large with all there is in it: holidays,
/// exams, applications closing and load shedding to come. The month grows out
/// of the year and shrinks back into it.
class DatesTab extends StatefulWidget {
  const DatesTab({
    this.addToCalendar = addToPhoneCalendar,
    this.clock = DateTime.now,
    super.key,
  });

  final AddToCalendar addToCalendar;
  final DateTime Function() clock;

  @override
  State<DatesTab> createState() => _DatesTabState();
}

class _DatesTabState extends State<DatesTab> with TickerProviderStateMixin {
  /// How far to the side a month or a year starts.
  static const _aside = 26.0;

  /// The slowest flick to a side that turns the page, in pixels a second.
  static const _flick = 300.0;

  final _places = GrowthPlaces();

  /// From the year, at 0, to a month, at 1.
  late final AnimationController _grow;
  late final CurvedAnimation _grown;
  late final Animation<double> _monthAppearing;

  late final _turn = AnimationController(
    vsync: this,
    duration: Motion.turn,
    value: 1,
  );
  double _from = _aside;

  /// The month laid out: the one open, or the last one while it shrinks back.
  DateTime? _month;

  /// The month whose place in the year is empty, as it is on its way.
  final _away = ValueNotifier<DateTime?>(null);

  /// How far the year was scrolled when a month took its place.
  double _yearOffset = 0;

  /// What the dates were worked out from, and the dates.
  Object? _source;
  late DatesBook _book;

  /// What the year's page shows, and the page: kept, so that a month opening or
  /// turning doesn't build it again.
  (DatesBook, int)? _yearShown;
  late YearPage _yearPage;

  @override
  void initState() {
    super.initState();
    _month = context.read<DatesCubit>().state.month;
    _grow = AnimationController(
      vsync: this,
      duration: Motion.grow,
      reverseDuration: Motion.medium,
      value: _month == null ? 0 : 1,
    )..addStatusListener(_landed);
    _grown = CurvedAnimation(
      parent: _grow,
      curve: Motion.enter,
      reverseCurve: Motion.enter.flipped,
    );
    _monthAppearing = _grown.drive(
      CurveTween(curve: const Interval(Growth.pageComes, 1)),
    );
  }

  @override
  void dispose() {
    _grown.dispose();
    _grow.dispose();
    _turn.dispose();
    _away.dispose();
    super.dispose();
  }

  /// The parts of the home state shown here; anything else leaves the screen as
  /// it is.
  static bool _changed(HomeState before, HomeState now) =>
      before.nowCard != now.nowCard ||
      !identical(before.items, now.items) ||
      before.picked != now.picked;

  DatesBook _bookFor(HomeState state, DateTime today) {
    final HomeState(:nowCard, :items, :picked) = state;
    final source = (nowCard!.allHolidays, nowCard.power, items, picked, today);
    if (source != _source) {
      _source = source;
      _book = DatesBook(
        now: nowCard,
        items: state.forYou ?? const <FeedItem>[],
        today: today,
      );
    }
    return _book;
  }

  void _moved(BuildContext context, DatesState state) {
    final before = _month;
    final month = state.month;
    if (month == null) {
      if (before != null) {
        _fly(toMonth: false);
      } else if (_yearShown case (final book, final shown)?) {
        final year = state.year ?? book.opensAt;
        if (year != shown) {
          _slide(later: year > shown);
        }
      }
      return;
    }
    _month = month;
    if (before == null || _grow.status == AnimationStatus.reverse) {
      _fly(toMonth: true);
    } else {
      _slide(later: month.isAfter(before));
      PrimaryScrollController.of(context).toTop(context);
    }
  }

  void _fly({required bool toMonth}) {
    _away.value = _month;
    final scroll = PrimaryScrollController.of(context);
    if (_grow.isDismissed && scroll.hasClients) {
      _yearOffset = scroll.offset;
      scroll.jumpTo(0);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _grow.value = toMonth ? 1 : 0;
    } else {
      unawaited(toMonth ? _grow.forward() : _grow.reverse());
    }
  }

  void _landed(AnimationStatus status) {
    if (status.isAnimating) {
      return;
    }
    setState(() {
      if (status.isDismissed) {
        _month = _away.value = null;
        final scroll = PrimaryScrollController.of(context);
        if (scroll.hasClients) {
          scroll.jumpTo(_yearOffset);
        }
      }
    });
  }

  void _slide({required bool later}) {
    _from = later ? _aside : -_aside;
    _turn
      ..value = 0
      ..run(context);
  }

  /// A flick to a side turns to the month, or the year, beside this one.
  void _flicked(DragEndDetails drag) {
    final speed = drag.primaryVelocity ?? 0;
    if (speed.abs() < _flick) {
      return;
    }
    final step = speed < 0 ? 1 : -1;
    final cubit = context.read<DatesCubit>();
    if (_month case final month?) {
      if (_book.monthBeside(month, step) case final beside?) {
        cubit.open(beside);
      }
    } else if (_yearShown case (_, final year)?) {
      if (_book.yearBeside(year, step) case final beside?) {
        cubit.showYear(beside);
      }
    }
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<DatesCubit, DatesState>(
    listener: _moved,
    builder: (context, state) => _BackToYear(
      monthOpen: state.month != null,
      child: WhileShown<HomeCubit, HomeState>(
        buildWhen: _changed,
        builder: (context, home) => home.nowCard == null
            ? const Center(child: CircularProgressIndicator())
            : EachMinute(
                now: widget.clock,
                builder: (context, minute) =>
                    _dates(_bookFor(home, dayOf(minute)), state.year),
              ),
      ),
    ),
  );

  Widget _dates(DatesBook book, int? picked) {
    final month = _month;
    final flying = _grow.isAnimating;
    final year = _yearFor((book, month?.year ?? picked ?? book.opensAt));
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          ignoring: flying,
          child: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragEnd: _flicked,
            child: RefreshIndicator(
              onRefresh: context.read<HomeCubit>().refresh,
              child: CustomScrollView(
                primary: true,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  if (month == null)
                    SliverToBoxAdapter(child: year)
                  else
                    SliverFadeTransition(
                      opacity: _monthAppearing,
                      sliver: _monthPage(book, book.month(month), flying),
                    ),
                  const SliverPadding(padding: EdgeInsets.only(bottom: 28)),
                ],
              ),
            ),
          ),
        ),
        // The year waits there, laid out, for the month to come back to it.
        if (month != null)
          Offstage(
            offstage: !flying,
            child: Growth(
              grown: _grown,
              month: book.month(month),
              places: _places,
              yearOffset: _yearOffset,
              year: year,
            ),
          ),
      ],
    );
  }

  YearPage _yearFor((DatesBook, int) shown) {
    if (shown != _yearShown) {
      _yearShown = shown;
      final (book, year) = shown;
      final cubit = context.read<DatesCubit>();
      _yearPage = YearPage(
        key: _places.year,
        book: book,
        year: year,
        months: _places.months,
        away: _away,
        turn: _turn,
        from: _from,
        onMonth: cubit.open,
        onYear: cubit.showYear,
      );
    }
    return _yearPage;
  }

  Widget _monthPage(DatesBook book, MonthDates month, bool growing) {
    final cubit = context.read<DatesCubit>();
    return MonthPage(
      book: book,
      month: month,
      name: _places.name,
      days: _places.days,
      growing: growing,
      turn: _turn,
      from: _from,
      onBack: cubit.back,
      onTurned: cubit.open,
      onDay: (day, entries) => showDates(
        context,
        entries,
        day: day,
        today: book.today,
        addToCalendar: widget.addToCalendar,
      ),
    );
  }
}

/// Android's back leads from a month to its year, while the tab is on show.
class _BackToYear extends StatelessWidget {
  const _BackToYear({required this.monthOpen, required this.child});

  final bool monthOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final leads = monthOpen && TickerMode.valuesOf(context).enabled;
    return PopScope(
      canPop: !leads,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && leads) {
          context.read<DatesCubit>().back();
        }
      },
      child: child,
    );
  }
}
