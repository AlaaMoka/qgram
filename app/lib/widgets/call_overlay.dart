import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Gorgeous Telegram-style Voice/Video Call overlay with pulsing rings & E2EE/PQ emoji verification key.
class CallOverlay extends StatefulWidget {
  final QCallState call;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onToggleCamera;
  final VoidCallback onEnd;

  const CallOverlay({
    super.key,
    required this.call,
    required this.onToggleMute,
    required this.onToggleSpeaker,
    required this.onToggleCamera,
    required this.onEnd,
  });

  @override
  State<CallOverlay> createState() => _CallOverlayState();
}

class _CallOverlayState extends State<CallOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.call;
    final tier = c.chat.cryptoTier;
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [const Color(0xFF060A14), tier.colorA.withValues(alpha: 0.45), tier.colorB.withValues(alpha: 0.35)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),
              // Telegram E2EE/PQ 4-emoji verification pill!
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(tier.icon, size: 15, color: tier.colorA),
                    const SizedBox(width: 8),
                    Text(c.verificationEmojis.join(' '), style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Text(tier.shortLabel, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              const Spacer(),
              AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) {
                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Builder(builder: (_) {
                          final v = (_pulse.value + i * 0.33) % 1.0;
                          return Container(
                            width: 140 + v * 130,
                            height: 140 + v * 130,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tier.colorA.withValues(alpha: (1 - v) * 0.5),
                                width: 2,
                              ),
                            ),
                          );
                        }),
                      child!,
                    ],
                  );
                },
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hexToColor(c.chat.avatarColor),
                    border: Border.all(color: Colors.white30, width: 3),
                    boxShadow: [BoxShadow(color: tier.colorA.withValues(alpha: 0.45), blurRadius: 32)],
                  ),
                  child: Center(
                    child: Text(c.chat.initials, style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(c.chat.title, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                c.elapsedSec == 0
                    ? (c.isVideo ? 'Establishing PQ Video Call...' : 'Establishing PQ Voice Call...')
                    : formatDuration(c.elapsedSec),
                style: const TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 42),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ctrlBtn(c.muted ? Icons.mic_off_rounded : Icons.mic_rounded, c.muted ? Colors.white : Colors.white24, c.muted ? Colors.black : Colors.white, widget.onToggleMute),
                    const SizedBox(width: 22),
                    _ctrlBtn(c.speaker ? Icons.volume_up_rounded : Icons.volume_down_rounded, Colors.white24, Colors.white, widget.onToggleSpeaker),
                    if (c.isVideo) ...[
                      const SizedBox(width: 22),
                      _ctrlBtn(c.cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded, Colors.white24, Colors.white, widget.onToggleCamera),
                    ],
                    const SizedBox(width: 22),
                    _ctrlBtn(Icons.call_end_rounded, const Color(0xFFF43F5E), Colors.white, widget.onEnd, size: 68),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ctrlBtn(IconData icon, Color bg, Color fg, VoidCallback onTap, {double size = 56}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: bg, boxShadow: [BoxShadow(color: bg.withValues(alpha: 0.4), blurRadius: 16)]),
        child: Icon(icon, color: fg, size: size * 0.44),
      ),
    );
  }
}
