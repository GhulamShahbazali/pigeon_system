import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

/// A WhatsApp-style playable voice note: round play/pause button, a seekable
/// waveform with a draggable thumb, and the duration below it. Owns its own
/// [AudioPlayer] so each note plays independently.
class VoiceBubble extends StatefulWidget {
  final String url;
  final int? durationSeconds;
  final bool isMe;

  const VoiceBubble({
    super.key,
    required this.url,
    required this.durationSeconds,
    required this.isMe,
  });

  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  final AudioPlayer _player = AudioPlayer();
  bool _loaded = false;
  bool _loading = false;

  @override
  void dispose() {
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
        if (_player.processingState == ProcessingState.completed) {
          await _player.seek(Duration.zero);
        }
        await _player.play();
      }
    } catch (_) {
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
    } catch (_) {}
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

  _WaveformPainter({
    required this.fraction,
    required this.played,
    required this.unplayed,
  });

  // A fixed, speech-like bar pattern (normalized 0..1) so the waveform looks
  // organic and stable across rebuilds.
  static const List<double> _bars = [
    0.25, 0.45, 0.70, 0.40, 0.85, 0.55, 0.30, 0.65, 1.00, 0.50,
    0.35, 0.75, 0.45, 0.90, 0.60, 0.30, 0.55, 0.80, 0.40, 0.70,
    0.50, 0.25, 0.65, 0.95, 0.45, 0.60, 0.35, 0.75, 0.50, 0.30,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const barW = 2.5;
    final n = _bars.length;
    final gap = (size.width - n * barW) / (n - 1);
    final midY = size.height / 2;
    final playedBars = (fraction * n).round();

    for (var i = 0; i < n; i++) {
      final x = i * (barW + gap) + barW / 2;
      final h = (_bars[i] * (size.height - 6)).clamp(3.0, size.height);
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
      old.fraction != fraction || old.played != played || old.unplayed != unplayed;
}
