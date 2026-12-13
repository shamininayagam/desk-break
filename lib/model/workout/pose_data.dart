import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Normalized joint landmark representing a detected body point.
///
/// Encapsulates the 2D coordinate space and detection confidence score.
/// By normalizing this into an independent class, downstream analyzers
/// are decoupled from specific third-party library types (e.g. ML Kit's [PoseLandmark]).
class PoseJoint {
  /// X-coordinate in the frame's coordinate space.
  final double x;

  /// Y-coordinate in the frame's coordinate space.
  final double y;

  /// Detection confidence probability in the range [0.0, 1.0].
  /// Landmarks with likelihood < 0.5 are considered untrustworthy.
  final double likelihood;

  const PoseJoint({
    required this.x,
    required this.y,
    required this.likelihood,
  });

  /// Factory adapter creating a normalized [PoseJoint] from ML Kit's [PoseLandmark].
  factory PoseJoint.fromLandmark(PoseLandmark landmark) {
    return PoseJoint(
      x: landmark.x,
      y: landmark.y,
      likelihood: landmark.likelihood,
    );
  }
}

/// Abstracted pose frame containing the key joints needed for squat analysis.
///
/// Architectural Seam (per `FLUTTER_POSE_DETECTION_POC.md` §5a):
/// Instead of passing raw ML Kit `Pose` objects (which expose all 33 BlazePose landmarks)
/// into the squat counter, this frame extracts only the three relevant joints:
/// [hip], [knee], and [ankle].
///
/// This serves as an abstraction seam:
/// 1. Decouples exercise counting algorithms from the underlying ML inference engine.
/// 2. If the inference model is later migrated (e.g., to MediaPipe, TFLite MoveNet,
///    or Apple Vision), only this factory needs updating, leaving `SquatCounter` untouched.
/// 3. Dynamically selects the more confident side (left vs. right) to handle angled bodies,
///    side-profile squats, and self-occlusions gracefully.
class SquatPoseFrame {
  /// The hip joint (left or right, whichever has higher detection likelihood).
  final PoseJoint? hip;

  /// The knee joint (left or right, whichever has higher detection likelihood).
  final PoseJoint? knee;

  /// The ankle joint (left or right, whichever has higher detection likelihood).
  final PoseJoint? ankle;

  const SquatPoseFrame({
    this.hip,
    this.knee,
    this.ankle,
  });

  /// Factory creating a [SquatPoseFrame] from ML Kit's raw [Pose].
  ///
  /// Selects the hip, knee, and ankle from the same dominant leg side (left vs right)
  /// to ensure accurate single-leg knee angle calculation without cross-body joint mixing.
  factory SquatPoseFrame.fromPose(Pose pose) {
    final leftHip = pose.landmarks[PoseLandmarkType.leftHip];
    final leftKnee = pose.landmarks[PoseLandmarkType.leftKnee];
    final leftAnkle = pose.landmarks[PoseLandmarkType.leftAnkle];

    final rightHip = pose.landmarks[PoseLandmarkType.rightHip];
    final rightKnee = pose.landmarks[PoseLandmarkType.rightKnee];
    final rightAnkle = pose.landmarks[PoseLandmarkType.rightAnkle];

    final leftScore = (leftHip?.likelihood ?? 0.0) +
        (leftKnee?.likelihood ?? 0.0) +
        (leftAnkle?.likelihood ?? 0.0);

    final rightScore = (rightHip?.likelihood ?? 0.0) +
        (rightKnee?.likelihood ?? 0.0) +
        (rightAnkle?.likelihood ?? 0.0);

    final isLeft = leftScore >= rightScore;

    return SquatPoseFrame(
      hip: isLeft && leftHip != null
          ? PoseJoint.fromLandmark(leftHip)
          : (rightHip != null ? PoseJoint.fromLandmark(rightHip) : null),
      knee: isLeft && leftKnee != null
          ? PoseJoint.fromLandmark(leftKnee)
          : (rightKnee != null ? PoseJoint.fromLandmark(rightKnee) : null),
      ankle: isLeft && leftAnkle != null
          ? PoseJoint.fromLandmark(leftAnkle)
          : (rightAnkle != null ? PoseJoint.fromLandmark(rightAnkle) : null),
    );
  }
}

/// Abstracted pose frame containing the key joints needed for push-up analysis.
///
/// Extracts the upper-body and trunk joints ([shoulder], [elbow], [wrist], [hip], [knee])
/// needed to compute elbow flexion, torso orientation, and plank rigidity, dynamically
/// picking the higher-confidence side (left vs right) as an atomic unit to prevent
/// cross-body joint mixing.
class PushUpPoseFrame {
  /// The shoulder joint on the dominant side.
  final PoseJoint? shoulder;

  /// The elbow joint on the dominant side.
  final PoseJoint? elbow;

  /// The wrist joint on the dominant side.
  final PoseJoint? wrist;

  /// The hip joint on the dominant side.
  final PoseJoint? hip;

  /// The knee joint on the dominant side.
  final PoseJoint? knee;

  /// Whether the left side joints were selected as dominant.
  final bool isLeftSide;

  const PushUpPoseFrame({
    this.shoulder,
    this.elbow,
    this.wrist,
    this.hip,
    this.knee,
    this.isLeftSide = false,
  });

  /// Factory creating a [PushUpPoseFrame] from ML Kit's raw [Pose].
  ///
  /// Evaluates aggregate landmark likelihood for the left side vs right side
  /// across upper body and hip, selecting all joints exclusively from the
  /// higher-scoring side to ensure geometric consistency.
  factory PushUpPoseFrame.fromPose(Pose pose) {
    final leftShoulder = pose.landmarks[PoseLandmarkType.leftShoulder];
    final leftElbow = pose.landmarks[PoseLandmarkType.leftElbow];
    final leftWrist = pose.landmarks[PoseLandmarkType.leftWrist];
    final leftHip = pose.landmarks[PoseLandmarkType.leftHip];
    final leftKnee = pose.landmarks[PoseLandmarkType.leftKnee];

    final rightShoulder = pose.landmarks[PoseLandmarkType.rightShoulder];
    final rightElbow = pose.landmarks[PoseLandmarkType.rightElbow];
    final rightWrist = pose.landmarks[PoseLandmarkType.rightWrist];
    final rightHip = pose.landmarks[PoseLandmarkType.rightHip];
    final rightKnee = pose.landmarks[PoseLandmarkType.rightKnee];

    final leftScore = (leftShoulder?.likelihood ?? 0.0) +
        (leftElbow?.likelihood ?? 0.0) +
        (leftWrist?.likelihood ?? 0.0) +
        (leftHip?.likelihood ?? 0.0);

    final rightScore = (rightShoulder?.likelihood ?? 0.0) +
        (rightElbow?.likelihood ?? 0.0) +
        (rightWrist?.likelihood ?? 0.0) +
        (rightHip?.likelihood ?? 0.0);

    final bool useLeft = leftScore >= rightScore;

    final s = useLeft ? leftShoulder : rightShoulder;
    final e = useLeft ? leftElbow : rightElbow;
    final w = useLeft ? leftWrist : rightWrist;
    final h = useLeft ? leftHip : rightHip;
    final k = useLeft ? leftKnee : rightKnee;

    return PushUpPoseFrame(
      shoulder: s != null ? PoseJoint.fromLandmark(s) : null,
      elbow: e != null ? PoseJoint.fromLandmark(e) : null,
      wrist: w != null ? PoseJoint.fromLandmark(w) : null,
      hip: h != null ? PoseJoint.fromLandmark(h) : null,
      knee: k != null ? PoseJoint.fromLandmark(k) : null,
      isLeftSide: useLeft,
    );
  }
}

