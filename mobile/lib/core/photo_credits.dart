import 'package:flutter/foundation.dart';

/// Photographers whose free licence asks for a credit. The photos are used by
/// the server (`backend/src/modules/bots/data/pigeon-photos.ts`); the app may
/// crop them. Shown under Settings → About → licences.
const _credits = [
  '"Motyion Waley Sialkoti Pigeons" and "Teddy pigeon" by Muhammad Mamoor, '
      'Wikimedia Commons, CC BY-SA 4.0\nhttps://creativecommons.org/licenses/by-sa/4.0/',
  '"Kabootare assile tehran" by Natarodi, Wikimedia Commons, CC BY-SA 3.0\n'
      'https://creativecommons.org/licenses/by-sa/3.0/',
  '"Tippler Pigeon" by Sundaramoorthy K, Wikimedia Commons, CC BY 4.0\n'
      'https://creativecommons.org/licenses/by/4.0/',
  '"Bhati Gate" by meemainseen, Flickr, CC BY 2.0\n'
      'https://creativecommons.org/licenses/by/2.0/',
];

void registerPhotoCredits() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Photos'], 'Some photos are cropped.\n\n${_credits.join('\n\n')}');
  });
}
