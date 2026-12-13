import 'package:flutter/material.dart';

/// Semantic color tokens for DeskBreak.
///
/// Mirrors `pogo_alarm`'s token-first dark UI aesthetic with high-contrast
/// accents for live camera HUDs and exercise state feedback.
abstract final class AppColors {
  // Surfaces
  static const Color background = Color(0xFF0E0F14);
  static const Color surface = Color(0xFF171923);
  static const Color surfaceElevated = Color(0xFF212433);
  static const Color border = Color(0xFF2C3144);

  // Text
  static const Color textPrimary = Color(0xFFF5F7FA);
  static const Color textSecondary = Color(0xFFA0A8B8);
  static const Color textMuted = Color(0xFF6B7280);

  // Brand & Accents
  static const Color primary = Color(0xFF6C63FF);
  static const Color secondary = Color(0xFF2DD4BF);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);

  // Exercise-specific accents
  static const Color squats = Color(0xFF8B5CF6);
  static const Color pushUps = Color(0xFFF97316);
  static const Color jumpingJacks = Color(0xFF14B8A6);
  static const Color handRaise = Color(0xFF06B6D4);
  static const Color postureCheck = Color(0xFF10B981);
  static const Color tPose = Color(0xFFEAB308);
  static const Color dance = Color(0xFFEC4899);
}
