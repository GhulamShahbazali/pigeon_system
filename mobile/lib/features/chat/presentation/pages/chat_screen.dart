import 'dart:async';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../core/ads/screen_route.dart';
import '../../../../config/env/app_env.dart';
import '../../../../core/widgets/options_sheet.dart';
import '../../../../core/widgets/report.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/local_storage/secure_storage_service.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/online_dot.dart';
import '../../../../core/widgets/image_picker_helper.dart';
import '../../../notifications/data/unread_badges.dart';
import '../../data/chat_repository.dart';
import '../../data/models/chat_models.dart';
import '../../../../core/result/result.dart';
import '../widgets/voice_bubble.dart';
import 'video_player_screen.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/logging/app_logger.dart';

class ChatScreen extends StatefulWidget {
  final String contactName;
  final String? conversationId;
  final String? otherUserId;
  final String? contactPhotoUrl;
  final bool isOnline;

  const ChatScreen({
    super.key,
    required this.contactName,
    this.conversationId,
    this.otherUserId,
    this.contactPhotoUrl,
    this.isOnline = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  AppStrings get s => AppStrings.current;

  final ChatRepository _repo = sl<ChatRepository>();
  final SocketService _socket = sl<SocketService>();
  final SecureStorageService _storage = sl<SecureStorageService>();

  final _textController = TextEditingController();
  final _scroll = ScrollController();
  final _recorder = AudioRecorder();

  List<MessageModel> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _hasText = false;
  bool _showAttachBar = false;

  String? _myId;
  String? _conversationId;

  // WhatsApp-style receipts: the other side's read/delivered message ids.
  String? _otherReadId;
  String? _otherDeliveredId;

  // Voice recording state
  bool _isRecording = false;
  String? _recordPath;
  Duration _recordElapsed = Duration.zero;
  Timer? _recordTimer;
  final List<double> _ampSamples = []; // mic levels of the whole take
  late bool _online = widget.isOnline;
  StreamSubscription<Amplitude>? _ampSub;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    _socket.onPresenceUpdate(_onPresence);
    _loadPresence();
    _textController.addListener(() {
      final has = _textController.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
    _bootstrap();
  }

  /// Not every entry point (profile, notification) knows the current status.
  Future<void> _loadPresence() async {
    final id = widget.otherUserId;
    if (id == null || id.isEmpty) return;
    final res = await _repo.getUser(id);
    if (!mounted) return;
    res.when(
      success: (u) => setState(() => _online = u['is_online'] == true),
      failure: (_, __) {},
    );
  }

  void _onPresence(dynamic data) {
    if (!mounted || data is! Map) return;
    if (data['user_id']?.toString() != widget.otherUserId) return;
    setState(() => _online = data['online'] == true);
  }

  Future<void> _bootstrap() async {
    _myId = await _storage.getUserId();
    // Opened by user id only (e.g. from a profile)? Resolve any existing
    // conversation with that user so messages sent earlier reload on reopen,
    // instead of showing an empty "Say salam" every time.
    if (_conversationId == null && widget.otherUserId != null) {
      final res = await _repo.findConversationWith(widget.otherUserId!);
      if (mounted && res.isSuccess) {
        final cid = (res as dynamic).data as String?;
        if (cid != null && cid.isNotEmpty) _conversationId = cid;
      }
    }
    if (_conversationId != null) {
      _socket.subscribeChat(_conversationId!);
      await _loadMessages();
    } else {
      if (mounted) setState(() => _loading = false);
    }
    _socket.onMessageNew(_onIncoming);
    _socket.onChatRead(_onChatRead);
    _socket.onChatDelivered(_onChatDelivered);
  }

  void _onChatRead(dynamic data) {
    if (data is! Map || data['user_id']?.toString() == _myId) return;
    final id = data['last_read_message_id']?.toString();
    if (id != null && mounted) setState(() => _otherReadId = id);
  }

  void _onChatDelivered(dynamic data) {
    if (data is! Map || data['user_id']?.toString() == _myId) return;
    final id = data['last_delivered_message_id']?.toString();
    if (id != null && mounted) setState(() => _otherDeliveredId = id);
  }

  /// Add a message, or replace it if one with the same id is already present.
  /// Prevents duplicates when the socket echo and the HTTP send-response race.
  void _upsertMessage(MessageModel msg) {
    final idx = _messages.indexWhere((m) => m.id == msg.id);
    if (idx >= 0) {
      _messages[idx] = msg;
    } else {
      _messages.add(msg);
    }
  }

  void _onIncoming(dynamic data) {
    if (data is! Map) return;
    if (data['conversation_id']?.toString() != _conversationId) return;
    final msg = MessageModel.fromJson(Map<String, dynamic>.from(data));
    final alreadyHad = _messages.any((m) => m.id == msg.id);
    setState(() => _upsertMessage(msg));
    if (alreadyHad) return; // my own echo — nothing more to do
    _jumpToBottom();
    if (_conversationId != null) {
      _repo.markRead(_conversationId!, msg.id).then((_) => sl<UnreadBadges>().refreshChats());
    }
  }

  Future<void> _loadMessages() async {
    final res = await _repo.getMessages(_conversationId!);
    if (!mounted) return;
    res.when(
      success: (page) {
        setState(() {
          _messages = page.messages;
          _otherReadId = page.otherLastReadMessageId;
          _otherDeliveredId = page.otherLastDeliveredMessageId;
          _loading = false;
        });
        sl<UnreadBadges>().refreshChats(); // loading a chat marks it read
        // reverse ListView keeps us pinned to the newest message — no manual scroll,
        // so the chat opens straight at the end (like WhatsApp), no visible jump.
      },
      failure: (_, __) => setState(() => _loading = false),
    );
  }

  /// With a reverse ListView, index 0 is the bottom; nudge to it only when the
  /// user is already near the bottom so we don't yank them away from history.
  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients && _scroll.position.pixels < 200) {
        _scroll.animateTo(0,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  @override
  void dispose() {
    if (_conversationId != null) _socket.unsubscribeChat(_conversationId!);
    _socket.offPresenceUpdate(_onPresence);
    _socket.off('message.new');
    _socket.off('chat.read');
    _socket.off('chat.delivered');
    _recordTimer?.cancel();
    _ampSub?.cancel();
    _recorder.dispose();
    _textController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ── sending ────────────────────────────────────────────────────────────────
  Future<void> _sendText() async {
    final body = _textController.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    final res = await _repo.sendText(
      conversationId: _conversationId,
      toUserId: _conversationId == null ? widget.otherUserId : null,
      body: body,
    );
    if (!mounted) return;
    res.when(
      success: (msg) {
        _textController.clear();
        _adoptConversation(msg);
        setState(() {
          _upsertMessage(msg); // socket echo may have already added it
          _sending = false;
        });
        _jumpToBottom();
      },
      failure: (m, __) {
        setState(() => _sending = false);
        _toast(m);
      },
    );
  }

  void _adoptConversation(MessageModel msg) {
    if (_conversationId == null && msg.conversationId.isNotEmpty) {
      _conversationId = msg.conversationId;
      _socket.subscribeChat(_conversationId!);
    }
  }

  /// Squeeze the whole take into [bars] peaks — what the voice bubble draws.
  static List<double> _peaks(List<double> levels, {int bars = 32}) {
    if (levels.length <= bars) return List.of(levels);
    return List.generate(bars, (i) {
      final from = i * levels.length ~/ bars;
      final to = (i + 1) * levels.length ~/ bars;
      final peak = levels.sublist(from, to).reduce((a, b) => a > b ? a : b);
      return double.parse(peak.toStringAsFixed(2));
    });
  }

  Future<void> _sendMediaFile(String path, String type, {List<double>? waveform}) async {
    setState(() => _sending = true);
    final up = await _repo.uploadMedia(path);
    if (!mounted) return;
    if (up is! Success<UploadedMedia>) {
      setState(() => _sending = false);
      _toast(s.uploadFailed);
      return;
    }
    final res = await _repo.sendMedia(
      conversationId: _conversationId,
      toUserId: _conversationId == null ? widget.otherUserId : null,
      type: type,
      mediaUrl: up.data.url,
      durationSeconds: type == 'voice' && _recordElapsed.inSeconds > 0 ? _recordElapsed.inSeconds : null,
      waveform: waveform,
    );
    if (!mounted) return;
    res.when(
      success: (msg) {
        _adoptConversation(msg);
        setState(() {
          _upsertMessage(msg); // socket echo may have already added it
          _sending = false;
        });
        _jumpToBottom();
      },
      failure: (m, __) {
        setState(() => _sending = false);
        _toast(m);
      },
    );
  }

  // ── voice recording ─────────────────────────────────────────────────────────
  Future<void> _startRecording() async {
    try {
      if (!await _recorder.hasPermission()) {
        _toast(s.micPermissionNeeded);
        return;
      }
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      _recordPath = path;
      _recordElapsed = Duration.zero;
      _ampSamples.clear();
      setState(() => _isRecording = true);
      // Drive the recording waveform from the real mic level (WhatsApp-style).
      _ampSub?.cancel();
      _ampSub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen((amp) {
        // current is dBFS (~ -45 quiet .. 0 loud) → normalize to 0..1.
        final level = ((amp.current + 45) / 45).clamp(0.06, 1.0);
        if (!mounted) return;
        setState(() => _ampSamples.add(level));
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordElapsed += const Duration(seconds: 1));
      });
    } catch (e, stack) {
      AppLogger.error('VOICE', 'recording did not start', e, stack);
      _toast(s.recordingNotStarted);
    }
  }

  Future<void> _cancelRecording() async {
    _recordTimer?.cancel();
    _ampSub?.cancel();
    _ampSub = null;
    try {
      await _recorder.stop();
    } catch (e) {
      AppLogger.warn('VOICE', 'recording did not stop cleanly', e);
    }
    setState(() {
      _isRecording = false;
      _recordPath = null;
      _recordElapsed = Duration.zero;
      _ampSamples.clear();
    });
  }

  Future<void> _stopAndSendRecording() async {
    _recordTimer?.cancel();
    _ampSub?.cancel();
    _ampSub = null;
    String? path;
    try {
      path = await _recorder.stop();
    } catch (e) {
      AppLogger.warn('VOICE', 'recording did not stop cleanly', e);
    }
    final finalPath = path ?? _recordPath;
    final elapsed = _recordElapsed;
    setState(() => _isRecording = false);
    if (finalPath == null || elapsed.inSeconds < 1) {
      _toast(s.recordingTooShort);
      setState(() => _recordElapsed = Duration.zero);
      return;
    }
    await _sendMediaFile(finalPath, 'voice', waveform: _peaks(_ampSamples));
    if (!mounted) return;
    setState(() => _recordElapsed = Duration.zero);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppStrings.of(context); // rebuild when the language changes
    return Scaffold(
      backgroundColor: AppColors.chatBg,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Row(
          children: [
            AppAvatar(
              text: widget.contactName.isNotEmpty ? widget.contactName : 'U',
              imageUrl: widget.contactPhotoUrl,
              size: 36,
              gradient: AppColors.avatarBlue,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(widget.contactName, style: AppTextStyles.bodyBold,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      if (_online) const OnlineDot(),
                    ],
                  ),
                  if (_online)
                    Text(s.onlineLabel,
                        style: AppTextStyles.caption.copyWith(
                            color: AppColors.ok, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _buildMessagesArea()),
            if (_showAttachBar) _buildAttachmentPanel(),
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessagesArea() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.brand));
    }
    if (_messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.chat_bubble_outline_rounded, size: 46, color: AppColors.muted),
              const SizedBox(height: 10),
              Text(s.saySalam, style: AppTextStyles.cardTitle, textAlign: TextAlign.center),
              const SizedBox(height: 4),
              Text(s.sendFirstMessage,
                  style: AppTextStyles.caption, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    // Precompute how far the other side has read/delivered (by position), so each
    // of my bubbles can show the right tick without rescanning the whole list.
    final readIdx = _otherReadId == null ? -1 : _messages.indexWhere((m) => m.id == _otherReadId);
    final deliveredIdx = _otherDeliveredId == null ? -1 : _messages.indexWhere((m) => m.id == _otherDeliveredId);

    // reverse:true → index 0 is the newest, pinned to the bottom. Opening the chat
    // lands at the latest message with no scroll animation, and new messages slot in
    // at the bottom smoothly — exactly like WhatsApp.
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      itemCount: _messages.length,
      // Every new message shifts all indexes. Key bubbles by message id so each
      // keeps its own state — otherwise a new voice note inherits the previous
      // note's audio player and plays the wrong recording.
      findChildIndexCallback: (key) {
        final idx = _messages.indexWhere((m) => m.id == (key as ValueKey<String>).value);
        return idx < 0 ? null : _messages.length - 1 - idx;
      },
      itemBuilder: (context, i) {
        final realIndex = _messages.length - 1 - i;
        final msg = _messages[realIndex];
        return KeyedSubtree(
          key: ValueKey<String>(msg.id),
          child: GestureDetector(
            onLongPress: msg.senderId == _myId ? null : () => _openMessageOptions(msg),
            child: _buildMessageBubble(msg, realIndex, readIdx, deliveredIdx),
          ),
        );
      },
    );
  }

  Widget _buildInputBar() {
    if (_isRecording) return _buildRecordingBar();
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.hair)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // The rounded input pill: attach · text · camera (WhatsApp layout).
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 48, maxHeight: 130),
                padding: const EdgeInsets.only(left: 4, right: 10),
                decoration: BoxDecoration(
                  color: AppColors.soft,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(8),
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        _showAttachBar ? Icons.close_rounded : Icons.add_rounded,
                        color: AppColors.ink2,
                        size: 24,
                      ),
                      onPressed: () => setState(() => _showAttachBar = !_showAttachBar),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: TextField(
                          controller: _textController,
                          minLines: 1,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          keyboardType: TextInputType.multiline,
                          style: AppTextStyles.body.copyWith(color: AppColors.ink, height: 1.3),
                          cursorColor: AppColors.brand,
                          decoration: InputDecoration(
                            hintText: s.messageAction,
                            hintStyle: AppTextStyles.body.copyWith(color: AppColors.mut),
                            border: InputBorder.none,
                            isCollapsed: true,
                          ),
                        ),
                      ),
                    ),
                    if (!_hasText) ...[
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 11),
                        child: InkWell(
                          onTap: () async {
                            final file = await ImagePickerHelper.pickFromCamera();
                            if (file != null) _sendMediaFile(file.path, 'image');
                          },
                          child: const Icon(Icons.camera_alt_rounded, size: 22, color: AppColors.mut),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 7),
            _buildSendOrMicButton(),
          ],
        ),
      ),
    );
  }

  /// Mic when the field is empty, Send (paper plane) the moment the user types.
  Widget _buildSendOrMicButton() {
    final isSend = _hasText;
    return GestureDetector(
      onTap: _sending ? null : (isSend ? _sendText : _startRecording),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 48,
        height: 48,
        decoration: const BoxDecoration(color: AppColors.brand, shape: BoxShape.circle),
        child: _sending
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Icon(isSend ? Icons.send_rounded : Icons.mic_rounded, color: Colors.white, size: 22),
      ),
    );
  }

  Widget _buildRecordingBar() {
    final m = _recordElapsed.inMinutes;
    final s = (_recordElapsed.inSeconds % 60).toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.hair)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Cancel the take.
            GestureDetector(
              onTap: _cancelRecording,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 26),
              ),
            ),
            // Live recording pill: pulsing mic · timer · animated waveform.
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.danger50,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Row(
                  children: [
                    const _PulsingMic(),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 42,
                      child: Text('$m:$s',
                          style: AppTextStyles.bodyBold.copyWith(color: AppColors.danger)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: _RecordingWave(levels: _ampSamples)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 7),
            // Send the take.
            GestureDetector(
              onTap: _sending ? null : _stopAndSendRecording,
              child: Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(color: AppColors.brand, shape: BoxShape.circle),
                child: _sending
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentPanel() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      color: AppColors.card,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _AttachOption(
            icon: Icons.camera_alt_rounded, label: s.camera, color: AppColors.brand, bg: AppColors.brand50,
            onTap: () async {
              setState(() => _showAttachBar = false);
              final file = await ImagePickerHelper.pickFromCamera();
              if (file != null) _sendMediaFile(file.path, 'image');
            },
          ),
          _AttachOption(
            icon: Icons.image_rounded, label: s.gallery, color: AppColors.purpleImage, bg: AppColors.purpleBg,
            onTap: () async {
              setState(() => _showAttachBar = false);
              final file = await ImagePickerHelper.pickFromGallery();
              if (file != null) _sendMediaFile(file.path, 'image');
            },
          ),
          _AttachOption(
            icon: Icons.videocam_rounded, label: s.video, color: AppColors.pinkVideo, bg: AppColors.pinkBg,
            onTap: () async {
              setState(() => _showAttachBar = false);
              final file = await ImagePickerHelper.pickVideoFromGallery();
              if (file != null) _sendMediaFile(file.path, 'video');
            },
          ),
          _AttachOption(
            icon: Icons.mic_rounded, label: s.voice, color: AppColors.ok, bg: AppColors.ok50,
            onTap: () {
              setState(() => _showAttachBar = false);
              _startRecording();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openMessageOptions(MessageModel msg) async {
    final wantsReport = await showOptionsSheet<bool>(context, [
      (true, Icons.flag_outlined, s.reportMessage, true),
    ]);
    if (wantsReport == true && mounted) await report(context, ReportTarget.message, msg.id);
  }

  Widget _buildMessageBubble(MessageModel msg, int index, int readIdx, int deliveredIdx) {
    final isMe = msg.senderId == _myId;
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isMe ? AppColors.brand : AppColors.card,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
          boxShadow: AppShadows.xs,
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            _buildMessageContent(msg, isMe),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  msg.timeLabel,
                  style: AppTextStyles.caption.copyWith(
                      color: isMe ? AppColors.white90 : AppColors.mut, fontSize: 10),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  _tick(index, readIdx, deliveredIdx),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// WhatsApp ticks on my messages: single ✓ = sent, double ✓✓ grey = delivered,
  /// double ✓✓ green = read/seen.
  Widget _tick(int index, int readIdx, int deliveredIdx) {
    if (readIdx >= 0 && index <= readIdx) {
      return const Icon(Icons.done_all_rounded, size: 15, color: Color(0xFF53E27A));
    }
    if (deliveredIdx >= 0 && index <= deliveredIdx) {
      return const Icon(Icons.done_all_rounded, size: 15, color: Colors.white70);
    }
    return const Icon(Icons.done_rounded, size: 15, color: Colors.white70);
  }

  Widget _buildMessageContent(MessageModel msg, bool isMe) {
    final mediaUrl = AppEnv.resolveMediaUrl(msg.media?.url) ?? '';
    switch (msg.type) {
      case 'voice':
        return VoiceBubble(
          url: mediaUrl,
          durationSeconds: msg.media?.durationSeconds,
          waveform: msg.media?.waveform,
          isMe: isMe,
        );
      case 'image':
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            mediaUrl,
            width: 200,
            fit: BoxFit.cover,
            loadingBuilder: (c, w, p) => p == null
                ? w
                : Container(
                    width: 200, height: 150, alignment: Alignment.center,
                    child: const CircularProgressIndicator(strokeWidth: 2, color: AppColors.brand)),
            errorBuilder: (c, e, __) {
              AppLogger.image(mediaUrl, e);
              return Container(
                width: 200, height: 120, color: AppColors.soft,
                child: const Icon(Icons.broken_image_outlined, color: AppColors.mut));
            },
          ),
        );
      case 'video':
        final url = mediaUrl;
        return GestureDetector(
          onTap: url.isEmpty
              ? null
              : () => Navigator.of(context).push(
                  ScreenRoute('/messages/video', builder: (_) => VideoPlayerScreen(url: url))),
          child: Container(
            width: 200,
            height: 130,
            decoration: BoxDecoration(gradient: AppColors.duskMesh, borderRadius: BorderRadius.circular(12)),
            child: const Center(
              child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 44)),
          ),
        );
      default:
        return Text(
          msg.body ?? '',
          style: AppTextStyles.body.copyWith(color: isMe ? Colors.white : AppColors.ink),
        );
    }
  }
}

/// A softly pulsing red mic, shown while recording (WhatsApp-style).
class _PulsingMic extends StatefulWidget {
  const _PulsingMic();
  @override
  State<_PulsingMic> createState() => _PulsingMicState();
}

class _PulsingMicState extends State<_PulsingMic> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.4, end: 1.0).animate(_c),
        child: const Icon(Icons.mic_rounded, color: AppColors.danger, size: 24),
      );
}

/// A live waveform driven by the real mic levels while recording — the bars
/// scroll in from the right and rise/fall with the voice (WhatsApp-style).
class _RecordingWave extends StatelessWidget {
  final List<double> levels;
  const _RecordingWave({required this.levels});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(double.infinity, 24),
        painter: _RecordingWavePainter(List<double>.from(levels)),
      );
}

class _RecordingWavePainter extends CustomPainter {
  final List<double> levels;
  _RecordingWavePainter(this.levels);

  @override
  void paint(Canvas canvas, Size size) {
    const barW = 2.5;
    const step = 5.0;
    final maxBars = (size.width / step).floor().clamp(1, 60);
    // Show the most recent samples, newest flush to the right edge.
    final shown = levels.length > maxBars
        ? levels.sublist(levels.length - maxBars)
        : levels;
    final midY = size.height / 2;
    final paint = Paint()
      ..color = AppColors.danger.withValues(alpha: 0.6)
      ..strokeWidth = barW
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < shown.length; i++) {
      final x = size.width - (shown.length - i) * step + barW / 2;
      final h = (shown[i].clamp(0.06, 1.0)) * (size.height - 4);
      canvas.drawLine(Offset(x, midY - h / 2), Offset(x, midY + h / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_RecordingWavePainter old) => true;
}

class _AttachOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color bg;
  final VoidCallback? onTap;

  const _AttachOption({
    required this.icon,
    required this.label,
    required this.color,
    required this.bg,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 4),
          Text(label, style: AppTextStyles.captionBold.copyWith(color: AppColors.ink2)),
        ],
      ),
    );
  }
}
