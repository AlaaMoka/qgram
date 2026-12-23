import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Glowing Telegram Stories strip shown at the top of the chat list.
class StoriesBar extends StatelessWidget {
  final List<QStory> stories;
  final QGramPalette palette;
  final bool isArabic;
  final ValueChanged<QStory> onOpenStory;

  const StoriesBar({
    super.key,
    required this.stories,
    required this.palette,
    required this.isArabic,
    required this.onOpenStory,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        itemCount: stories.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [palette.accent, palette.accentSecondary]),
                      ),
                      child: const Center(
                        child: Text('A', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 19,
                        height: 19,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.bgSidebar,
                        ),
                        padding: const EdgeInsets.all(2),
                        child: Container(
                          decoration: BoxDecoration(shape: BoxShape.circle, color: palette.accentSecondary),
                          child: const Icon(Icons.add_rounded, size: 13, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  isArabic ? 'قصتك' : 'My Story',
                  style: TextStyle(fontSize: 11, color: palette.textSecondary, fontWeight: FontWeight.w500),
                ),
              ],
            );
          }

          final story = stories[index - 1];
          final gA = hexToColor(story.gradientA);
          final gB = hexToColor(story.gradientB);
          return GestureDetector(
            onTap: () => onOpenStory(story),
            child: Column(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: story.viewed
                        ? LinearGradient(colors: [palette.textMuted.withValues(alpha: 0.4), palette.textMuted.withValues(alpha: 0.25)])
                        : LinearGradient(colors: [gA, gB], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    boxShadow: story.viewed
                        ? null
                        : [BoxShadow(color: gA.withValues(alpha: 0.35), blurRadius: 10)],
                  ),
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, color: palette.bgSidebar),
                    padding: const EdgeInsets.all(2),
                    child: Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, color: hexToColor(story.color)),
                      child: Center(
                        child: Text(
                          story.initials,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  story.userName,
                  style: TextStyle(
                    fontSize: 11,
                    color: story.viewed ? palette.textMuted : palette.textPrimary,
                    fontWeight: story.viewed ? FontWeight.w400 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Full-screen animated Telegram Story Viewer dialog.
class StoryViewerDialog extends StatefulWidget {
  final QStory story;

  const StoryViewerDialog({super.key, required this.story});

  @override
  State<StoryViewerDialog> createState() => _StoryViewerDialogState();
}

class _StoryViewerDialogState extends State<StoryViewerDialog> {
  double _progress = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) return;
      setState(() {
        _progress += 0.012;
        if (_progress >= 1.0) {
          _timer?.cancel();
          Navigator.of(context).pop();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gA = hexToColor(widget.story.gradientA);
    final gB = hexToColor(widget.story.gradientB);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 680),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [gA, gB, const Color(0xFF090D16)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _progress,
                      minHeight: 3.5,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.white24,
                        child: Text(widget.story.initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.story.userName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                            const Text('QGram Story • encrypted', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                    ),
                    child: Text(
                      widget.story.caption,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, height: 1.4),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Row(
                      children: [
                        Text('Reply to story...', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        Spacer(),
                        Text('🔥  ❤️  ⚡', style: TextStyle(fontSize: 16)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
