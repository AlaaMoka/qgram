import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';

/// Interactive Telegram voice message waveform player with play/pause, scrub, and 1x/1.5x/2x speed.
class VoiceWaveform extends StatefulWidget {
  final List<int> bars;
  final int durationSec;
  final Color activeColor;
  final Color inactiveColor;
  final Color buttonBg;
  final Color textColor;

  const VoiceWaveform({
    super.key,
    required this.bars,
    required this.durationSec,
    required this.activeColor,
    required this.inactiveColor,
    required this.buttonBg,
    required this.textColor,
  });

  @override
  State<VoiceWaveform> createState() => _VoiceWaveformState();
}

class _VoiceWaveformState extends State<VoiceWaveform> {
  bool _playing = false;
  double _progress = 0.0;
  double _speed = 1.0;
  Timer? _timer;

  void _toggle() {
    if (_playing) {
      _timer?.cancel();
      setState(() => _playing = false);
      return;
    }
    if (_progress >= 1.0) _progress = 0.0;
    setState(() => _playing = true);
    final totalMs = (widget.durationSec > 0 ? widget.durationSec : 12) * 1000;
    _timer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (!mounted) return;
      setState(() {
        _progress += (80 * _speed) / totalMs;
        if (_progress >= 1.0) {
          _progress = 0.0;
          _playing = false;
          _timer?.cancel();
        }
      });
    });
  }

  void _cycleSpeed() {
    setState(() {
      if (_speed == 1.0) {
        _speed = 1.5;
      } else if (_speed == 1.5) {
        _speed = 2.0;
      } else {
        _speed = 1.0;
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final samples = widget.bars.isEmpty
        ? const [18, 36, 52, 28, 70, 88, 60, 42, 76, 92, 54, 34, 62, 80, 48, 30, 56, 74, 40, 22]
        : widget.bars;
    final currentSec = (widget.durationSec * _progress).round();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: _toggle,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.buttonBg,
              boxShadow: _playing
                  ? [BoxShadow(color: widget.activeColor.withValues(alpha: 0.4), blurRadius: 12)]
                  : null,
            ),
            child: Icon(
              _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTapDown: (d) {
                final frac = (d.localPosition.dx / 150.0).clamp(0.0, 1.0);
                setState(() => _progress = frac);
              },
              child: SizedBox(
                width: 150,
                height: 28,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: List.generate(samples.length, (i) {
                    final active = (i / samples.length) <= _progress;
                    final h = (samples[i].clamp(12, 100) / 100.0) * 24.0;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 3,
                      height: h,
                      decoration: BoxDecoration(
                        color: active ? widget.activeColor : widget.inactiveColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Text(
                  _playing ? formatDuration(currentSec) : formatDuration(widget.durationSec),
                  style: TextStyle(fontSize: 11, color: widget.textColor.withValues(alpha: 0.78)),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _cycleSpeed,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: widget.textColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _speed == 1.0 ? '1x' : '${_speed}x',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: widget.textColor),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
