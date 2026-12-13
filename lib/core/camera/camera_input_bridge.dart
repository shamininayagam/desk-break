import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Bridge service translating Flutter's Camera plugin stream into ML Kit [InputImage] format.
class CameraInputBridge {
  /// Locates and returns the front-facing camera description.
  /// Falls back to the first available camera if no front camera exists.
  static Future<CameraDescription?> getFrontCamera() async {
    final cameras = await availableCameras();
    try {
      return cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
    } catch (_) {
      return cameras.isNotEmpty ? cameras.first : null;
    }
  }

  /// Instantiates and configures a [CameraController] suitable for ML stream processing.
  static CameraController createController(CameraDescription camera) {
    return CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );
  }

  /// Converts a raw [CameraImage] received from the camera stream into an [InputImage].
  static InputImage? inputImageFromCameraImage({
    required CameraImage image,
    required CameraDescription camera,
    DeviceOrientation? deviceOrientation,
  }) {
    final rotation = calculateRotation(
      sensorOrientation: camera.sensorOrientation,
      lensDirection: camera.lensDirection,
      deviceOrientation: deviceOrientation,
    );

    final format = Platform.isAndroid
        ? InputImageFormat.nv21
        : InputImageFormat.bgra8888;

    final plane = image.planes.first;

    Uint8List bytes;
    if (image.planes.length == 1) {
      bytes = plane.bytes;
    } else {
      final allBytes = WriteBuffer();
      for (final p in image.planes) {
        allBytes.putUint8List(p.bytes);
      }
      bytes = allBytes.done().buffer.asUint8List();
    }

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  static InputImageRotation calculateRotation({
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
    DeviceOrientation? deviceOrientation,
  }) {
    var rotationCompensation = 0;
    if (deviceOrientation != null) {
      switch (deviceOrientation) {
        case DeviceOrientation.portraitUp:
          rotationCompensation = 0;
          break;
        case DeviceOrientation.landscapeLeft:
          rotationCompensation = 90;
          break;
        case DeviceOrientation.portraitDown:
          rotationCompensation = 180;
          break;
        case DeviceOrientation.landscapeRight:
          rotationCompensation = 270;
          break;
      }
    }

    int totalRotation;
    if (lensDirection == CameraLensDirection.front) {
      totalRotation = (sensorOrientation + rotationCompensation) % 360;
    } else {
      totalRotation = (sensorOrientation - rotationCompensation + 360) % 360;
    }

    switch (totalRotation) {
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      case 0:
      default:
        return InputImageRotation.rotation0deg;
    }
  }
}
