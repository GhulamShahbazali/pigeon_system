import '../../../../core/localization/app_strings.dart';

// Chat domain models mapped from the backend REST + socket payloads.

class ChatMediaModel {
  final String url;
  final String kind; // voice | image | video
  final int? durationSeconds;
  final String? thumbUrl;

  /// Recorded mic levels (0..1) of a voice note; null for older messages.
  final List<double>? waveform;

  ChatMediaModel({
    required this.url,
    required this.kind,
    this.durationSeconds,
    this.thumbUrl,
    this.waveform,
  });

  factory ChatMediaModel.fromJson(Map<String, dynamic> json) => ChatMediaModel(
        url: json['url']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'image',
        durationSeconds: (json['duration_seconds'] as num?)?.toInt(),
        thumbUrl: json['thumb_url']?.toString(),
        waveform: (json['waveform'] as List?)?.whereType<num>().map((v) => v.toDouble()).toList(),
      );
}

class MessageModel {
  final String id;
  final String conversationId;
  final String senderId;
  final String type; // text | voice | image | video
  final String? body;
  final ChatMediaModel? media;
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.type,
    this.body,
    this.media,
    required this.createdAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) => MessageModel(
        id: json['id']?.toString() ?? '',
        conversationId: json['conversation_id']?.toString() ?? '',
        senderId: json['sender_id']?.toString() ?? '',
        type: json['type']?.toString() ?? 'text',
        body: json['body']?.toString(),
        media: json['media'] is Map<String, dynamic>
            ? ChatMediaModel.fromJson(json['media'] as Map<String, dynamic>)
            : null,
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
            DateTime.now(),
      );

  String get timeLabel {
    final h = createdAt.hour;
    final m = createdAt.minute.toString().padLeft(2, '0');
    final hour12 = h % 12 == 0 ? 12 : h % 12;
    final ampm = h < 12 ? 'AM' : 'PM';
    return '$hour12:$m $ampm';
  }
}

/// One inbox row — the conversation plus the other participant's profile.
class ConversationModel {
  final String id;
  final String status; // active | pending
  final DateTime? lastMessageAt;
  final String? otherUserId;
  final String otherName;
  final String? otherPhotoUrl;
  final String? lastMessagePreview;
  final bool isOnline;
  final bool isUnread;

  ConversationModel({
    required this.id,
    required this.status,
    this.lastMessageAt,
    this.otherUserId,
    required this.otherName,
    this.otherPhotoUrl,
    this.lastMessagePreview,
    this.isOnline = false,
    this.isUnread = false,
  });

  ConversationModel copyWith({
    String? otherName,
    String? otherPhotoUrl,
    String? lastMessagePreview,
    bool? isOnline,
  }) =>
      ConversationModel(
        id: id,
        status: status,
        lastMessageAt: lastMessageAt,
        otherUserId: otherUserId,
        otherName: otherName ?? this.otherName,
        otherPhotoUrl: otherPhotoUrl ?? this.otherPhotoUrl,
        lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
        isOnline: isOnline ?? this.isOnline,
        isUnread: isUnread,
      );

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final other = json['other_user'] as Map<String, dynamic>?;
    final last = json['last_message'] as Map<String, dynamic>?;
    String? preview;
    if (last != null) {
      switch (last['type']?.toString()) {
        case 'voice':
          preview = AppStrings.current.voiceMessage;
          break;
        case 'image':
          preview = AppStrings.current.photoMessage;
          break;
        case 'video':
          preview = AppStrings.current.videoMessage;
          break;
        default:
          preview = last['body']?.toString();
      }
    }
    return ConversationModel(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'active',
      lastMessageAt: DateTime.tryParse(json['last_message_at']?.toString() ?? '')?.toLocal(),
      otherUserId: (other?['id'] ?? json['other_user_id'])?.toString(),
      otherName: other?['display_name']?.toString() ?? AppStrings.current.flyer,
      otherPhotoUrl: other?['photo_url']?.toString(),
      lastMessagePreview: preview,
      isOnline: other?['is_online'] == true,
      isUnread: json['is_unread'] == true,
    );
  }

  String get timeLabel {
    final t = lastMessageAt;
    if (t == null) return '';
    final now = DateTime.now();
    if (t.year == now.year && t.month == now.month && t.day == now.day) {
      final hour12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
      return '$hour12:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
    }
    final diff = now.difference(t).inDays;
    if (diff == 1) return AppStrings.current.yesterdayShort;
    if (diff < 7) return AppStrings.current.daysShort(diff);
    return '${t.day}/${t.month}';
  }
}
