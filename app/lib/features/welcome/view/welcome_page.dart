import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/motion.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/core/data/gas_prices.dart';
import 'package:lanka_radar/core/data/interests.dart';
import 'package:lanka_radar/features/prices/widgets/place_picker.dart';
import 'package:lanka_radar/features/welcome/cubit/welcome_cubit.dart';

/// Asks what to follow and for which district: before the tabs on a fresh
/// install, where it can be skipped, and from the menu later.
class WelcomePage extends StatelessWidget {
  const WelcomePage({this.fresh = false, super.key});

  /// From the menu, with what is followed now.
  static Route<void> route() =>
      MaterialPageRoute(builder: (context) => const WelcomePage());

  /// Over the tabs on a fresh install. It is there from the first frame on, and
  /// fades away to what was read behind it.
  static PageRoute<void> firstRoute(BuildContext context) => PageRouteBuilder(
    transitionDuration: WidgetsBinding.instance.firstFrameRasterized
        ? Motion.of(context, Motion.medium)
        : Duration.zero,
    reverseTransitionDuration: Motion.of(context, Motion.long),
    pageBuilder: (context, _, _) => const WelcomePage(fresh: true),
    transitionsBuilder: (context, animation, _, page) =>
        FadeTransition(opacity: animation, child: page),
  );

  final bool fresh;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) {
      final cubit = WelcomeCubit(
        context.read(),
        context.read(),
        context.read(),
        fresh: fresh,
      );
      if (!fresh) {
        unawaited(cubit.load());
      }
      return cubit;
    },
    child: _WelcomeView(fresh: fresh),
  );
}

class _WelcomeView extends StatelessWidget {
  const _WelcomeView({required this.fresh});

  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<WelcomeCubit>().state;
    return Scaffold(
      appBar: fresh ? null : AppBar(title: const Text('Topics and district')),
      body: state.loaded
          ? SafeArea(child: _Choices(state, fresh: fresh))
          : null,
      bottomNavigationBar: state.loaded ? _Buttons(fresh: fresh) : null,
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.fresh});

  final bool fresh;

  Future<void> _save(BuildContext context) async {
    await context.read<WelcomeCubit>().save();
    if (context.mounted) {
      _close(context);
    }
  }

  /// Once, however quickly the buttons are tapped: the tabs are under it.
  void _close(BuildContext context) {
    if (ModalRoute.isCurrentOf(context) ?? false) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(pageMargin, 8, pageMargin, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: () => unawaited(_save(context)),
            child: Text(fresh ? 'Start' : 'Save'),
          ),
          if (fresh) ...[
            const SizedBox(height: 4),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(64, 48),
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              onPressed: () => _close(context),
              child: const Text('Skip'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices(this.state, {required this.fresh});

  final WelcomeState state;
  final bool fresh;

  Future<void> _pickDistrict(BuildContext context) async {
    final cubit = context.read<WelcomeCubit>();
    final picked = await pickPlace(
      context,
      places: gasDistricts,
      chosen: state.district,
    );
    if (picked != null) {
      cubit.setDistrict(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<WelcomeCubit>();
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        if (fresh)
          Padding(
            padding: const EdgeInsets.fromLTRB(pageMargin, 44, pageMargin, 18),
            child: Semantics(
              header: true,
              child: Text(
                'What do you want to follow?',
                style: AppText.heading(context).copyWith(
                  // One line on a phone 360 wide.
                  fontSize: 27,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ),
        for (final interest in Interest.values)
          _InterestRow(
            interest,
            on: state.following.contains(interest),
            onTap: () => cubit.toggle(interest),
          ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: pageMargin),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                'Your district',
                style: AppText.row(context).copyWith(fontSize: 17),
              ),
              PlacePill(
                place: state.district,
                onTap: () => unawaited(_pickDistrict(context)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Something to follow, ticked while it is.
class _InterestRow extends StatelessWidget {
  const _InterestRow(this.interest, {required this.on, required this.onTap});

  final Interest interest;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Semantics(
        checked: on,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: pageMargin,
              vertical: 11,
            ),
            child: Row(
              children: [
                RoundIcon(
                  switch (interest) {
                    Interest.prices => AppIcons.priceTag,
                    Interest.power => AppIcons.power,
                    Interest.jobs => AppIcons.jobs,
                    Interest.exams => AppIcons.exams,
                    Interest.holidays => AppIcons.sun,
                    Interest.official => AppIcons.scroll,
                  },
                  size: 46,
                  iconSize: 25,
                  color: on ? null : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        interest.title,
                        style: AppText.row(context).copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        interest.words,
                        style: AppText.detail(context).copyWith(fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                _Tick(on: on),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final duration = Motion.of(context, Motion.short);
    return AnimatedContainer(
      duration: duration,
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.primary.withValues(alpha: on ? 1 : 0),
        border: Border.all(
          color: on ? colors.primary : colors.outline,
          width: 1.6,
        ),
      ),
      child: AnimatedScale(
        scale: on ? 1 : 0,
        duration: duration,
        child: Icon(AppIcons.check, size: 15, color: colors.onPrimary),
      ),
    );
  }
}
