import 'package:flutter/material.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/result/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/online_dot.dart';
import '../../../../core/widgets/search_page.dart';
import '../../../home/data/discovery_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/models/chat_models.dart';
import 'chat_screen.dart';

typedef _Results = ({List<ConversationModel> chats, List<UserCardModel> people});

/// Finds my conversations, and people I could start one with.
class ChatSearchScreen extends StatelessWidget {
  const ChatSearchScreen({super.key});

  Future<Result<_Results>> _load(String query) async {
    final chatRepo = sl<ChatRepository>();
    if (query.isEmpty) {
      final inbox = await chatRepo.getInbox();
      return inbox.when(
        success: (chats) => Success((chats: chats, people: const <UserCardModel>[])),
        failure: (message, code) => FailureResult(message: message, code: code),
      );
    }

    final (inbox, chats, people) = await (
      chatRepo.getInbox(),
      chatRepo.searchConversations(query),
      sl<DiscoveryRepository>().searchUsers(query),
    ).wait;
    return chats.when(
      failure: (message, code) => FailureResult(message: message, code: code),
      success: (found) => people.when(
        failure: (message, code) => FailureResult(message: message, code: code),
        success: (users) {
          // Inbox rows also carry the last message and online state.
          final rows = {for (final c in inbox.dataOrNull ?? const <ConversationModel>[]) c.id: c};
          final known = {for (final c in found) c.otherUserId};
          return Success((
            chats: [for (final c in found) rows[c.id] ?? c],
            people: users.where((u) => !known.contains(u.id)).toList(),
          ));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return SearchPage<_Results>(
      title: s.searchTitle,
      hint: s.searchChatsHint,
      load: _load,
      builder: (context, query, r) {
        if (r.chats.isEmpty && r.people.isEmpty) {
          return SearchEmpty(query.isEmpty ? s.noConversations : s.noPeopleFound);
        }
        void open(ChatScreen chat) => Navigator.of(context).push(ScreenRoute('/messages/chat/:name', banner: 'chat', builder: (_) => chat));
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          children: [
            if (r.chats.isNotEmpty) ...[
              Text(s.yourConversations, style: AppTextStyles.labelUppercase),
              for (final c in r.chats)
                _PersonRow(
                  name: c.otherName,
                  photoUrl: c.otherPhotoUrl,
                  isOnline: c.isOnline,
                  subtitle: (c.lastMessagePreview ?? '').isEmpty ? s.tapToOpenChat : c.lastMessagePreview!,
                  trailing: c.timeLabel,
                  onTap: () => open(ChatScreen(
                    conversationId: c.id,
                    otherUserId: c.otherUserId,
                    contactName: c.otherName,
                    contactPhotoUrl: c.otherPhotoUrl,
                    isOnline: c.isOnline,
                  )),
                ),
              const SizedBox(height: 18),
            ],
            if (r.people.isNotEmpty) ...[
              Text(s.startNewChat, style: AppTextStyles.labelUppercase),
              for (final u in r.people)
                _PersonRow(
                  name: u.displayName,
                  photoUrl: u.photoUrl,
                  subtitle: '@${u.username}',
                  onTap: () => open(ChatScreen(
                    otherUserId: u.id,
                    contactName: u.displayName,
                    contactPhotoUrl: u.photoUrl,
                  )),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _PersonRow extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final bool isOnline;
  final String subtitle;
  final String trailing;
  final VoidCallback onTap;

  const _PersonRow({
    required this.name,
    required this.photoUrl,
    this.isOnline = false,
    required this.subtitle,
    this.trailing = '',
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.hair))),
        child: Row(
          children: [
            AppAvatar(name: name, imageUrl: photoUrl, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.bodyBold),
                      ),
                      if (isOnline) const OnlineDot(),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(color: AppColors.mut)),
                ],
              ),
            ),
            if (trailing.isNotEmpty)
              Text(trailing, style: AppTextStyles.captionBold.copyWith(color: AppColors.mut, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
