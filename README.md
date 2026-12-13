# DeskBreak

An on-device, pose-guided Focus-Break & Posture Guard Flutter app built for desk workers—combining deep-work timers, minute periodic posture check-ins, and 7 real-time BlazePose movement engines with zero video stored or uploaded.

---

## 📌 Overview

- **What is this project?**
  DeskBreak is a standalone Flutter application that pairs a Pomodoro-style deep-work focus timer with on-device computer vision (Google ML Kit BlazePose) to guide seated posture checks and short micro-workout breaks.
- **What problem does it solve?**
  Desk workers often sit for hours without moving, slouching forward and losing track of time. Traditional fitness apps require too much setup, while passive timers don't verify that you actually stretched or fixed your posture.
- **Why did you build it?**
  This project was created as a clean, modular spin-off combining 6 biomechanical pose-detection engines from `pose_detection_poc` with the MVVM, Riverpod, GoRouter, and design-token architecture from `pogo_alarm`—stripping out all alarm, Firebase, app-blocking, and object-detection code, and adding a desk-native **Seated Posture Check-In**, **Focus Timer**, **Local Notifications**, and **Audio/Haptic Cues**.

---

## ✨ Features

- **Deep Work Focus Block & 5-Min Periodic Posture Check-Ins**: Configurable `25m`, `45m`, and `60m` focus timer with battery-friendly local notifications (`flutter_local_notifications`) nudging a 10-second posture check every 5 minutes and a guided break at completion.
- **7 On-Device Pose & Posture Engines**:
  - **Seated Posture Check-In** (`10s Hold`): Evaluates ear-to-shoulder vertical alignment and shoulder levelness to catch forward-head slouching.
  - **Hand Raises** (`8 Reps`), **T-Pose Stretch** (`3s Hold`), **Squats** (`5 Reps`), **Jumping Jacks** (`10 Reps`), **Push-Ups** (`4 Reps`), and **Kinetic Dance** (`15s`).
- **3 Desk-Pain-Oriented Guided Circuits**:
  - *Undo 2h of Hunching* (`Hand Raises` → `Posture Check` → `T-Pose Stretch`)
  - *3 PM Slump Reset* (`Jumping Jacks` → `Kinetic Dance`)
  - *Full-Body Strength Burst* (`Squats` → `Push-Ups`)
- **Live Camera HUD & Hands-Free Coaching**: Real-time `PosePainter` skeleton overlay (toggleable), `CircularRepRing` progress, shallow-form warnings, TTS + `HapticFeedback` cues (mute-toggleable), and local streak/rep persistence (`shared_preferences`).

---

## 🛠️ Tech Stack

- **Language**: Dart (`3.13.4`)
- **Framework**: Flutter (`3.47.5`)
- **State Management & Routing**: `flutter_riverpod`, `go_router`
- **Local Persistence**: `shared_preferences` (daily breaks, streak days, total reps)
- **On-Device ML & Hardware**: `camera`, `google_mlkit_pose_detection`, `permission_handler`, `flutter_local_notifications`, `timezone`, `flutter_tts`

---

## 🏗️ Project Structure

```text
desk_break/
├── android/                       # Android manifest & Gradle config (CAMERA, POST_NOTIFICATIONS)
├── ios/                           # iOS Info.plist & Podfile (iOS 15.5+, PERMISSION_CAMERA=1)
├── lib/
│   ├── core/
│   │   ├── camera/                # CameraInputBridge (NV21/BGRA8888 & rotation math)
│   │   ├── navigation/            # GoRouter configuration (/, /workout, /summary)
│   │   ├── permissions/           # CameraPermissionGate
│   │   ├── pose/                  # PoseDetectorService (_isBusy guard) & PosePainter
│   │   └── services/              # NotificationService & AudioCueService (TTS + Haptics)
│   ├── model/workout/
│   │   ├── controller/            # WorkoutTaskController (stream & lifecycle orchestrator)
│   │   ├── detector/              # Unified WorkoutTaskDetector & adapters
│   │   ├── engines/               # 7 exercise & posture state machines
│   │   └── break_routine.dart     # 3 preset circuits + RoutineStep definitions
│   ├── ui/src/                    # Design tokens (colors, spacing, radius, typography, theme)
│   ├── view_model/                # FocusTimerViewModel & StreakViewModel (Riverpod Notifiers)
│   └── views/                     # HomeScreen, WorkoutSessionScreen, BreakSummaryScreen
├── test/                          # Unit & widget tests (26 tests across 7 files)
├── pubspec.yaml
└── README.md
```

---

## ⚙️ Installation & Setup

### Prerequisites
- Flutter SDK `3.47.5+` / Dart `3.13.4+`
- Xcode (for iOS builds, targeting **iOS 15.5+**) or Android Studio / SDK (Android API 21+)
- A **physical iOS or Android device** (recommended) — `camera` and `google_mlkit_pose_detection` do not support macOS desktop or Web.

### Clone the Repository
```bash
git clone https://shamininayagam@github.com/shamininayagam/desk-break.git
cd desk-break
```

### Install Dependencies
```bash
flutter pub get
# For iOS builds:
cd ios && pod install && cd ..
```

### Run the Project
```bash
flutter devices
flutter run -d <device-id>
```

---

## 💻 Usage

1. **Grant Permissions**: On first launch, allow **Camera** and **Notification** permissions. All pose inference runs locally in memory—no video is recorded or uploaded.
2. **Start a Focus Block**: On the home dashboard, pick `25m`, `45m`, or `60m`, keep **5-min periodic posture check-ins** enabled, and tap **Start**.
3. **Respond to Nudges**:
   - Every 5 minutes, tap **Check Posture** to run a 10-second seated alignment check.
   - When the focus block ends, tap **Start Break** to run *Undo 2h of Hunching*.
4. **Live Workout Controls**: Prop your phone facing you. Use the top-right **eye icon** to toggle the skeleton overlay and the **speaker icon** to mute/unmute spoken rep & form cues.
5. **Review Summary**: Upon completion, view your **Form Accuracy %**, **Duration**, and **Completed Steps**, then return home to see updated **Breaks Today**, **Streak**, and **Total Reps**.

---

## 🧪 Testing

DeskBreak uses Flutter's built-in `flutter_test` framework for biomechanical kinematic unit tests, Riverpod ViewModel tests, and widget tests.

```bash
# Static analysis
flutter analyze

# Run all 26 unit & widget tests
flutter test
```

Test coverage includes:
- `test/posture_check_detector_test.dart` (aligned hold, slouch detection, shoulder tilt)
- `test/focus_timer_view_model_test.dart` (5-min posture check-in trigger & break completion)
- `test/squat_counter_test.dart`, `test/push_up_counter_test.dart`, `test/jumping_jacks_counter_test.dart`, `test/dance_counter_test.dart`
- `test/widget_test.dart`

---

## 📚 What I Learned

- **Non-Blocking ML Stream Concurrency**: Using an `_isBusy` frame-drop guard in `PoseDetectorService` prevents 30–60 FPS camera streams from queuing up inference calls and causing thermal/memory spikes.
- **Cross-Platform Camera Coordinate Mapping**: Aligning `PosePainter` requires matching `CameraPreview`'s rotated `previewSize` aspect ratio (`FittedBox(fit: BoxFit.cover)`) and computing `InputImageRotation` dynamically from `sensorOrientation` rather than hardcoding a rotation.
- **iOS Permission & Pod Gotchas**: `permission_handler` silently denies camera access on iOS unless `PERMISSION_CAMERA=1` is added to `GCC_PREPROCESSOR_DEFINITIONS` in `ios/Podfile`, and ML Kit requires `platform :ios, '15.5'`.


