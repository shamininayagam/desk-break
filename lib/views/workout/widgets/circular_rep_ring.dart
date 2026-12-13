import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../ui/src/tokens/app_colors.dart';
import '../../../ui/src/tokens/app_typography.dart';

/// Circular progress ring for rep-based and time-based exercises.
///
/// Inspired by `pogo_alarm`'s `CircularRepRing` widget.
class CircularRepRing extends StatelessWidget {
  final int currentCount;
  final int targetCount;
  final double progress;
  final Color accentColor;
  final bool isTimeBased;
  final bool dimmed;

  const CircularRepRing({
    super.key,
    required this.currentCount,
    required this.targetCount,
    required this.progress,
    required this.accentColor,
    this.isTimeBased = false,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: dimmed ? 0.4 : 1.0,
      child: SizedBox(
        width: 120,
        height: 120,
        child: CustomPaint(
          painter: _RingPainter(
            progress: progress.clamp(0.0, 1.0),
            accentColor: accentColor,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isTimeBased ? '${currentCount}s' : '$currentCount',
                  style: AppTypography.metric,
                ),
                Text(
                  isTimeBased ? 'of ${targetCount}s' : 'of $targetCount',
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color accentColor;

  _RingPainter({
    required this.progress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;
    const strokeWidth = 10.0;

    final trackPaint = Paint()
      ..color = AppColors.surfaceElevated
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final progressPaint = Paint()
      ..color = accentColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor;
  }
}
