import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lanka_radar/app/licenses.dart';

void main() {
  testWidgets("the Licenses page has the fonts' too", (tester) async {
    LicenseRegistry.reset();
    registerFontLicenses();

    final licenses = await tester.runAsync(LicenseRegistry.licenses.toList);

    expect(licenses!.expand((license) => license.packages), [
      'Albert Sans',
      'Phosphor Icons',
    ]);
    expect(licenses.last.paragraphs.first.text, contains('MIT License'));
  });
}
