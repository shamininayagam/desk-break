import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Service managing the lifecycle and concurrent inference execution of Google ML Kit's [PoseDetector].
///
/// Uses a non-blocking `_isBusy` frame-drop concurrency guard so 30–60 FPS camera streams
/// never queue up or cause thermal/memory spikes during on-device inference.
class PoseDetectorService {
  final PoseDetector _poseDetector;
  bool _isBusy = false;

  PoseDetectorService({
    PoseDetectionModel model = PoseDetectionModel.base,
    PoseDetectionMode mode = PoseDetectionMode.stream,
  }) : _poseDetector = PoseDetector(
          options: PoseDetectorOptions(
            model: model,
            mode: mode,
          ),
        );

  bool get isBusy => _isBusy;

  Future<List<Pose>?> processImage(InputImage inputImage) async {
    if (_isBusy) return null;
    _isBusy = true;

    try {
      return await _poseDetector.processImage(inputImage);
    } catch (_) {
      return null;
    } finally {
      _isBusy = false;
    }
  }

  Future<void> dispose() async {
    await _poseDetector.close();
  }
}
