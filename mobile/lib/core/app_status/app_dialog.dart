import '../ads/ads_service.dart';
import '../localization/app_strings.dart';

enum AppDialogType { maintenance, suspended, blocked, update, warning, message }

/// A dialog the server wants in front of the person (docs/product/admin-panel.md).
class AppDialog {
  final AppDialogType type;

  /// Set when closing it must be reported to the server.
  final String? id;
  final String? title;
  final String? message;
  final bool dismissible;
  final DateTime? until;
  final String? url;

  const AppDialog({
    required this.type,
    this.id,
    this.title,
    this.message,
    this.dismissible = false,
    this.until,
    this.url,
  });

  /// Null for a kind this version of the app does not know.
  static AppDialog? fromJson(Map<String, dynamic> json) {
    final type = AppDialogType.values.asNameMap()[json['type']];
    if (type == null) return null;
    return AppDialog(
      type: type,
      id: json['id'] as String?,
      title: json['title'] as String?,
      message: json['message'] as String?,
      dismissible: json['dismissible'] == true,
      until: DateTime.tryParse(json['until']?.toString() ?? '')?.toLocal(),
      url: json['url'] as String?,
    );
  }

  String titleIn(AppStrings s) => title ?? switch (type) {
        AppDialogType.maintenance => s.maintenanceTitle,
        AppDialogType.suspended => s.suspendedTitle,
        AppDialogType.blocked => s.blockedTitle,
        AppDialogType.update => s.updateTitle,
        AppDialogType.warning => s.warningTitle,
        AppDialogType.message => s.adminMessageTitle,
      };

  String messageIn(AppStrings s) => message ?? switch (type) {
        AppDialogType.maintenance => s.maintenanceBody,
        AppDialogType.suspended => s.suspendedBody,
        AppDialogType.blocked => s.blockedBody,
        AppDialogType.update => s.updateBody,
        AppDialogType.warning || AppDialogType.message => '',
      };
}

/// What the admin set for everybody.
class AppInfo {
  final String? notice;
  final String? supportWhatsApp;
  final String? privacyUrl;
  final String? termsUrl;

  /// Null when nobody is signed in.
  final AdsInfo? ads;

  const AppInfo({this.notice, this.supportWhatsApp, this.privacyUrl, this.termsUrl, this.ads});

  factory AppInfo.fromJson(Map<String, dynamic> json) => AppInfo(
        notice: json['notice'] as String?,
        supportWhatsApp: json['support_whatsapp'] as String?,
        privacyUrl: json['privacy_url'] as String?,
        termsUrl: json['terms_url'] as String?,
        ads: json['ads'] is Map ? AdsInfo.fromJson((json['ads'] as Map).cast<String, dynamic>()) : null,
      );
}
