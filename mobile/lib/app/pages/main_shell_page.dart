import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/di/injection_container.dart';
import '../../core/network/socket_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/localization/app_strings.dart';
import '../../features/chat/data/chat_repository.dart';
import '../../features/notifications/data/unread_badges.dart';
import '../bloc/navigation_bloc.dart';
import '../bloc/navigation_event.dart';
import '../bloc/navigation_state.dart';
import '../widgets/app_bottom_nav.dart';
import '../../features/home/presentation/pages/home_screen.dart';
import '../../features/tournaments/presentation/pages/tournaments_list_screen.dart';
import '../../features/records/presentation/pages/records_list_screen.dart';
import '../../features/settings/presentation/pages/profile_screen.dart';

class MainShellPage extends StatefulWidget {
  const MainShellPage({super.key});

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> with WidgetsBindingObserver {
  final SocketService _socket = sl<SocketService>();
  final ChatRepository _chatRepo = sl<ChatRepository>();
  final UnreadBadges _unread = sl<UnreadBadges>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // First login: the startup attempt had no token yet, so connect now.
    _socket.connect();
    _unread
      ..clear()
      ..refresh();
    _socket.onBellCount((_) => _unread.refreshNotifications());
    // Delivery receipts: whenever a message lands in my inbox — even if I'm not
    // viewing that chat — acknowledge delivery so the sender's tick turns
    // double-grey. Uses the dedicated 'message.incoming' event so leaving a
    // chat (which off()s 'message.new') never clears this listener.
    _socket.onMessageIncoming((data) {
      if (data is! Map) return;
      final convId = data['conversation_id']?.toString();
      final msgId = data['id']?.toString();
      if (convId != null && convId.isNotEmpty && msgId != null && msgId.isNotEmpty) {
        _chatRepo.markDelivered(convId, msgId);
      }
      _unread.refreshChats();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _socket.setActive(true);
      _socket.connect();
      // Events sent while in the background were missed.
      _unread.refresh();
    } else if (state == AppLifecycleState.paused) {
      _socket.setActive(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _socket.off('message.incoming');
    _socket.off('notification.bell_count');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NavigationBloc(),
      child: BlocBuilder<NavigationBloc, NavigationState>(
        builder: (context, state) {
          final pages = [
            const HomeScreen(),
            const TournamentsListScreen(),
            const RecordsListScreen(),
            const ProfileScreen(),
          ];

          return Scaffold(
            body: IndexedStack(
              index: state.selectedIndex,
              children: pages,
            ),
            bottomNavigationBar: AppBottomNav(
              selectedIndex: state.selectedIndex,
              onTabSelected: (index) {
                context.read<NavigationBloc>().add(NavigationTabChangedEvent(index));
              },
              onCreatePressed: () {
                _showCreateModal(context);
              },
            ),
          );
        },
      ),
    );
  }

  void _showCreateModal(BuildContext context) {
    final s = AppStrings.read(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  s.createNew,
                  style: AppTextStyles.sectionTitle,
                ),
                const SizedBox(height: 14),
                _buildCreateOption(
                  icon: Icons.emoji_events_outlined,
                  title: s.newTournament,
                  subtitle: s.tournamentSubtitle,
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/tournaments/create');
                  },
                ),
                const Divider(color: AppColors.hair, height: 1),
                _buildCreateOption(
                  icon: Icons.flight_takeoff_outlined,
                  title: s.dailyFlightRecord,
                  subtitle: s.recordSubtitle,
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/records/create');
                  },
                ),
                const Divider(color: AppColors.hair, height: 1),
                _buildCreateOption(
                  icon: Icons.edit_note_outlined,
                  title: s.newPostTitle,
                  subtitle: s.postSubtitle,
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/posts/create');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCreateOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.brand50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.brand, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodyBold),
                  Text(subtitle, style: AppTextStyles.caption),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.mut, size: 20),
          ],
        ),
      ),
    );
  }
}
