import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../core/camera/camera_input_bridge.dart';
import '../../../core/pose/pose_detector_service.dart';
import '../detector/workout_task_detector.dart';
import '../exercise_type.dart';

/// Orchestrates the camera stream, ML Kit pose inference, and active [WorkoutTaskDetector].
///
/// Modeled after `pogo_alarm`'s `WorkoutTaskController` with non-blocking frame dropping
/// and clean lifecycle disposal.
class WorkoutTaskController {
  final PoseDetectorService _poseDetectorService = PoseDetectorService();
  CameraController? _cameraController;
  CameraDescription? _cameraDescription;
  WorkoutTaskDetector? _detector;
  bool _isDisposed = false;

  final StreamController<List<Pose>> _posesController =
      StreamController<List<Pose>>.broadcast();
  final StreamController<WorkoutFrameUpdate> _updatesController =
      StreamController<WorkoutFrameUpdate>.broadcast();

  StreamSubscription<WorkoutFrameUpdate>? _detectorSub;

  CameraController? get cameraController => _cameraController;
  CameraDescription? get cameraDescription => _cameraDescription;
  Stream<List<Pose>> get onPoses => _posesController.stream;
  Stream<WorkoutFrameUpdate> get onUpdates => _updatesController.stream;

  Future<void> initializeCamera() async {
    final camera = await CameraInputBridge.getFrontCamera();
    if (camera == null) {
      throw StateError('No camera found on this device.');
    }
    _cameraDescription = camera;
    final controller = CameraInputBridge.createController(camera);
    await controller.initialize();
    if (_isDisposed) {
      await controller.dispose();
      return;
    }
    _cameraController = controller;
  }

  Future<void> startExercise({
    required ExerciseType exercise,
    required int target,
  }) async {
    await _detectorSub?.cancel();
    _detector?.dispose();

    final detector = WorkoutTaskDetector.forExercise(exercise, target: target);
    _detector = detector;
    _detectorSub = detector.updates.listen((update) {
      if (!_updatesController.isClosed) {
        _updatesController.add(update);
      }
    });

    final controller = _cameraController;
    final camera = _cameraDescription;
    if (controller == null || camera == null) return;

    if (!controller.value.isStreamingImages) {
      await controller.startImageStream((CameraImage image) async {
        if (_isDisposed || _poseDetectorService.isBusy) return;

        final inputImage = CameraInputBridge.inputImageFromCameraImage(
          image: image,
          camera: camera,
          deviceOrientation: controller.value.deviceOrientation,
        );
        if (inputImage == null) return;

        final poses = await _poseDetectorService.processImage(inputImage);
        if (_isDisposed || poses == null) return;

        if (!_posesController.isClosed) {
          _posesController.add(poses);
        }

        if (poses.isNotEmpty) {
          _detector?.onPoseDetected(poses.first);
        }
      });
    }
  }

  Future<void> stopStream() async {
    final controller = _cameraController;
    if (controller != null && controller.value.isStreamingImages) {
      try {
        await controller.stopImageStream();
      } catch (e) {
        debugPrint('Error stopping image stream: $e');
      }
    }
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await stopStream();
    await _detectorSub?.cancel();
    _detector?.dispose();
    await _poseDetectorService.dispose();
    await _cameraController?.dispose();
    await _posesController.close();
    await _updatesController.close();
  }
}
