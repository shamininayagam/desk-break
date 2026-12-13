import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../ui/src/tokens/app_colors.dart';
import '../../ui/src/tokens/app_radius.dart';
import '../../ui/src/tokens/app_spacing.dart';
import '../../ui/src/tokens/app_typography.dart';

/// Gating widget that verifies camera permission before rendering [child].
class CameraPermissionGate extends StatefulWidget {
  final Widget child;

  const CameraPermissionGate({super.key, required this.child});

  @override
  State<CameraPermissionGate> createState() => _CameraPermissionGateState();
}

class _CameraPermissionGateState extends State<CameraPermissionGate> {
  bool _isLoading = true;
  bool _isGranted = false;
  bool _isPermanentlyDenied = false;

  @override
  void initState() {
    super.initState();
    _checkAndRequestPermission();
  }

  Future<void> _checkAndRequestPermission() async {
    setState(() => _isLoading = true);

    final status = await Permission.camera.status;
    if (status.isGranted) {
      if (mounted) {
        setState(() {
          _isGranted = true;
          _isLoading = false;
        });
      }
      return;
    }

    final result = await Permission.camera.request();
    if (mounted) {
      setState(() {
        _isGranted = result.isGranted;
        _isPermanentlyDenied = result.isPermanentlyDenied;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_isGranted) {
      return widget.child;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.videocam_off_rounded,
                  size: 72,
                  color: AppColors.danger,
                ),
                const SizedBox(height: AppSpacing.xl),
                const Text(
                  'Camera Permission Required',
                  textAlign: TextAlign.center,
                  style: AppTypography.headline,
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'DeskBreak uses your front camera on-device to track your posture and count reps. No video is recorded or uploaded.',
                  textAlign: TextAlign.center,
                  style: AppTypography.body,
                ),
                const SizedBox(height: AppSpacing.xxl),
                ElevatedButton(
                  onPressed: () async {
                    if (_isPermanentlyDenied) {
                      await openAppSettings();
                    } else {
                      await _checkAndRequestPermission();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: AppRadius.button),
                  ),
                  child: Text(
                    _isPermanentlyDenied ? 'Open Settings' : 'Grant Permission',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
