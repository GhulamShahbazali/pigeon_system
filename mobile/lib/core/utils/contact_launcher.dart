import 'package:url_launcher/url_launcher.dart';
import '../../core/logging/app_logger.dart';

/// Digits of [phone] in international form, as wa.me needs them. A local number
/// ("0300 1234567") is taken as Pakistani.
String internationalDigits(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (phone.trim().startsWith('+')) return digits;
  if (digits.startsWith('00')) return digits.substring(2);
  if (digits.startsWith('0')) return '92${digits.substring(1)}';
  return digits;
}

/// Opens a WhatsApp chat with [phone]. False when nothing could open it.
Future<bool> openWhatsApp(String phone) =>
    _open(Uri.https('wa.me', '/${internationalDigits(phone)}'));

/// Opens the dialer with [phone] filled in. False when nothing could open it.
Future<bool> openDialer(String phone) =>
    _open(Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), '')));

/// Opens [url] outside the app. False when nothing could open it.
Future<bool> openLink(String url) => _open(Uri.parse(url));

Future<bool> _open(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    AppLogger.warn('OPEN', 'no app opened the ${uri.scheme} link', e);
    return false;
  }
}
