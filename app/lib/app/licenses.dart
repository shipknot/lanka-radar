import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Puts the licenses of the app's fonts on the Licenses page, beside those of
/// its packages. They are read only once that page opens.
void registerFontLicenses() => LicenseRegistry.addLicense(() async* {
  for (final (font, file) in const [
    ('Albert Sans', 'albert_sans/OFL.txt'),
    ('Phosphor Icons', 'phosphor/LICENSE.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      font,
    ], await rootBundle.loadString('assets/fonts/$file'));
  }
});
