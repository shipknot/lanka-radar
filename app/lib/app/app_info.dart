import 'package:package_info_plus/package_info_plus.dart';

/// Facts about the installed app.
class AppInfo {
  AppInfo({this._read = _installed});

  final Future<String> Function() _read;

  /// 0.1.0 (1): the version name and its build number, read when a page first
  /// asks for it.
  late final Future<String> version = _read();

  static Future<String> _installed() async {
    final package = await PackageInfo.fromPlatform();
    return '${package.version} (${package.buildNumber})';
  }
}
