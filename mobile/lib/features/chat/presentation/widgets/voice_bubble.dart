import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/logging/app_logger.dart';

/// A WhatsApp-style playable voice note: round play/pause button, a seekable
/// waveform with a draggable thumb, and the duration below it. Owns its own
/// [AudioPlayer] so each note plays independently.
class VoiceBubble extends StatefulWidget {
  final String url;
  final int? durationSeconds;

  /// Mic levels (0..1) captured while recording; null on older messages.
  final List<double>? waveform;
  final bool isMe;

  const VoiceBubble({
    super.key,
    required this.url,
    required this.durationSeconds,
    this.waveform,
    required this.isMe,
  });

  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  final AudioPlayer _player = AudioPlayer();
  bool _loaded = false;
  bool _loading = false;
  late final StreamSubscription<ProcessingState> _completionSub;

  @override
  void initState() {
    super.initState();
    // just_audio stays "playing" after the end; rewind so the button returns to
    // play and the next tap starts from the beginning.
    _completionSub = _player.processingStateStream.listen((s) async {
      if (s != ProcessingState.completed) return;
      await _player.pause();
      await _player.seek(Duration.zero);
    });
  }

  @override
  void dispose() {
    _completionSub.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    setState(() => _loading = true);
    await _player.setUrl(widget.url);
    _loaded = true;
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggle() async {
    try {
      await _ensureLoaded();
      if (_player.playing) {
        await _player.pause();
      } else {
        await _player.play();
      }
    } catch (e) {
      AppLogger.error('VOICE', 'could not play ${widget.url}', e);
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _seekTo(double frac) async {
    try {
      await _ensureLoaded();
      final total = _player.duration ?? Duration(seconds: widget.durationSeconds ?? 0);
      if (total.inMilliseconds > 0) {
        await _player.seek(total * frac.clamp(0.0, 1.0));
      }
    } catch (e) {
      AppLogger.warn('VOICE', 'could not seek', e);
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.isMe;
    final played = me ? Colors.white : AppColors.brand;
    final unplayed = me ? AppColors.white30 : AppColors.line;
    final iconColor = me ? AppColors.brand : Colors.white;
    final btnBg = me ? Colors.white : AppColors.brand;

    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snap) {
        final playing = snap.data?.playing ?? false;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Play / pause
            InkWell(
              onTap: _toggle,
              customBorder: const CircleBorder(),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: btnBg, shape: BoxShape.circle),
                child: _loading
                    ? Padding(
                        padding: const EdgeInsets.all(11),
                        child: CircularProgressIndicator(strokeWidth: 2, color: iconColor),
                      )
                    : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: iconColor, size: 24),
              ),
            ),
            const SizedBox(width: 10),
            StreamBuilder<Duration>(
              stream: _player.positionStream,
              builder: (context, posSnap) {
                final total = _player.duration ??
                    Duration(seconds: widget.durationSeconds ?? 0);
                final pos = posSnap.data ?? Duration.zero;
                final frac = total.inMilliseconds == 0
                    ? 0.0
                    : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
                final showElapsed = playing || pos > Duration.zero;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 150,
                      height: 30,
                      child: LayoutBuilder(
                        builder: (context, c) {
                          void seekAt(double dx) =>
                              _seekTo((dx / c.maxWidth).clamp(0.0, 1.0));
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (d) => seekAt(d.localPosition.dx),
                            onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
                            child: CustomPaint(
                              painter: _WaveformPainter(
                                fraction: frac,
                                played: played,
                                unplayed: unplayed,
                                bars: widget.waveform,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      showElapsed
                          ? _fmt(pos)
                          : (total > Duration.zero ? _fmt(total) : '0:00'),
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 11,
                        color: me ? AppColors.white70 : AppColors.mut,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final double fraction;
  final Color played;
  final Color unplayed;
  final List<double> bars;

  _WaveformPainter({
    required this.fraction,
    required this.played,
    required this.unplayed,
    required List<double>? bars,
  }) : bars = (bars == null || bars.isEmpty) ? _flat : bars;

  /// Notes sent before levels were stored: plain even bars, not a made-up wave.
  static final List<double> _flat = List.filled(32, 0.3);

  @override
  void paint(Canvas canvas, Size size) {
    const barW = 2.5;
    final n = bars.length;
    final gap = n > 1 ? (size.width - n * barW) / (n - 1) : 0.0;
    final midY = size.height / 2;
    final playedBars = (fraction * n).round();

    for (var i = 0; i < n; i++) {
      final x = i * (barW + gap) + barW / 2;
      final h = (bars[i] * (size.height - 6)).clamp(3.0, size.height);
      final paint = Paint()
        ..color = i < playedBars ? played : unplayed
        ..strokeWidth = barW
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x, midY - h / 2), Offset(x, midY + h / 2), paint);
    }

    // Seek thumb at the play head.
    final thumbX = (fraction * size.width).clamp(0.0, size.width);
    canvas.drawCircle(Offset(thumbX, midY), 5.5, Paint()..color = played);
    canvas.drawCircle(
      Offset(thumbX, midY),
      5.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.fraction != fraction ||
      old.played != played ||
      old.unplayed != unplayed ||
      old.bars != bars;
}
