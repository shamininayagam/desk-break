import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../ui/src/tokens/app_colors.dart';

/// CustomPainter rendering skeletal lines and joint landmarks over the camera preview.
class PosePainter extends CustomPainter {
  final List<Pose> poses;
  final Size imageSize;
  final InputImageRotation rotation;
  final bool isFrontCamera;

  PosePainter({
    required this.poses,
    required this.imageSize,
    required this.rotation,
    this.isFrontCamera = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (poses.isEmpty || imageSize == Size.zero) return;

    final paintJoint = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.fill;

    final paintLine = Paint()
      ..color = AppColors.success.withValues(alpha: 0.85)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    for (final pose in poses) {
      void drawLine(PoseLandmarkType type1, PoseLandmarkType type2) {
        final lm1 = pose.landmarks[type1];
        final lm2 = pose.landmarks[type2];
        if (lm1 == null || lm2 == null) return;
        if (lm1.likelihood < 0.5 || lm2.likelihood < 0.5) return;

        final p1 = _translateXy(lm1.x, lm1.y, size);
        final p2 = _translateXy(lm2.x, lm2.y, size);
        canvas.drawLine(p1, p2, paintLine);
      }

      // Upper body & arms
      drawLine(PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder);
      drawLine(PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow);
      drawLine(PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist);
      drawLine(PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow);
      drawLine(PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist);

      // Torso trunk
      drawLine(PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip);
      drawLine(PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip);
      drawLine(PoseLandmarkType.leftHip, PoseLandmarkType.rightHip);

      // Lower body & legs
      drawLine(PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee);
      drawLine(PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle);
      drawLine(PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee);
      drawLine(PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle);

      for (final lm in pose.landmarks.values) {
        if (lm.likelihood >= 0.5) {
          final pt = _translateXy(lm.x, lm.y, size);
          canvas.drawCircle(pt, 5.0, paintJoint);
        }
      }
    }
  }

  Offset _translateXy(double x, double y, Size size) {
    final isRotated = rotation == InputImageRotation.rotation90deg ||
        rotation == InputImageRotation.rotation270deg;

    final double sourceWidth = isRotated ? imageSize.height : imageSize.width;
    final double sourceHeight = isRotated ? imageSize.width : imageSize.height;

    final double scaleX = size.width / sourceWidth;
    final double scaleY = size.height / sourceHeight;

    double mappedX = x * scaleX;
    final double mappedY = y * scaleY;

    if (isFrontCamera) {
      mappedX = size.width - mappedX;
    }

    return Offset(mappedX, mappedY);
  }

  @override
  bool shouldRepaint(covariant PosePainter oldDelegate) {
    return oldDelegate.poses != poses || oldDelegate.imageSize != imageSize;
  }
}
