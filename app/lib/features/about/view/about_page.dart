import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lanka_radar/app/app_info.dart';
import 'package:lanka_radar/app/icons.dart';
import 'package:lanka_radar/app/kit.dart';
import 'package:lanka_radar/app/theme.dart';
import 'package:lanka_radar/app/viz/radar.dart';
import 'package:lanka_radar/core/links.dart';

/// The app's version, where its data comes from, its code, privacy policy and
/// licenses.
class AboutPage extends StatelessWidget {
  const AboutPage({this.open = openExternally, super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (context) => const AboutPage());

  static const name = 'Lanka Radar';
  static const repository = 'https://github.com/shipknot/lanka-radar';
  static const privacyPolicy =
      'https://shipknot.github.io/lanka-radar/privacy/';

  final OpenLink open;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: context.read<AppInfo>().version,
    builder: (context, read) {
      final version = read.data;
      return Scaffold(
        appBar: AppBar(title: const Text('About')),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _Introduction(version: version),
            OpenRow(
              icon: AppIcons.code,
              name: 'Source code',
              mark: AppIcons.leave,
              onTap: () => unawaited(open(Uri.parse(repository))),
            ),
            OpenRow(
              icon: AppIcons.privacy,
              name: 'Privacy policy',
              mark: AppIcons.leave,
              onTap: () => unawaited(open(Uri.parse(privacyPolicy))),
            ),
            OpenRow(
              icon: AppIcons.licenses,
              name: 'Licenses',
              onTap: () => showLicensePage(
                context: context,
                applicationName: name,
                applicationVersion: version,
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// The app's name and version beside its sign, what it is, and whose it isn't.
class _Introduction extends StatelessWidget {
  const _Introduction({required this.version});

  /// Null until read.
  final String? version;

  @override
  Widget build(BuildContext context) {
    final row = AppText.row(context);
    final quiet = AppText.detail(context).copyWith(fontSize: 14.3);
    return Padding(
      padding: const EdgeInsets.fromLTRB(pageMargin, 12, pageMargin, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Radar(size: 60, sweeping: false),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AboutPage.name,
                      style: row.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      version == null ? '' : 'Version $version',
                      style: quiet,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'What Sri Lankan official sources publish: gazettes, prices, '
            'rates, holidays and exams.',
            style: row.copyWith(fontWeight: FontWeight.w400, height: 1.4),
          ),
          const SizedBox(height: 10),
          Text(
            'An independent app by ShipKnot, not affiliated with the '
            'Government of Sri Lanka or any of these sources. Every item '
            'links to its official source.',
            style: quiet.copyWith(height: 1.4),
          ),
        ],
      ),
    );
  }
}
