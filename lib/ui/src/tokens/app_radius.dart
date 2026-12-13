import 'package:flutter/material.dart';

/// Standardized border radii.
abstract final class AppRadius {
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double pill = 999.0;

  static BorderRadius get card => BorderRadius.circular(lg);
  static BorderRadius get viewfinder => BorderRadius.circular(xl);
  static BorderRadius get button => BorderRadius.circular(md);
}
