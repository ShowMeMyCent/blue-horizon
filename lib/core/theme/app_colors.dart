import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF1565C0);
  static const secondary = Color(0xFF42A5F5);
  static const navy = Color(0xFF0D1B2A);
  static const background = Color(0xFFF7F9FC);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF172B4D);
  static const textSecondary = Color(0xFF718096);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFF59E0B);

  /// Reserved for emergency indicators only.
  static const emergency = Color(0xFFDC2626);

  static const border = Color(0xFFE3E8EF);
  static const primarySoft = Color(0xFFE8F1FB);
  static const emergencySoft = Color(0xFFFDECEC);
  static const warningSoft = Color(0xFFFEF5E6);
  static const warningText = Color(0xFFB45309);
  static const successSoft = Color(0xFFE8F6EE);
  static const offline = Color(0xFF8A94A6);
  static const offlineSoft = Color(0xFFEFF1F5);

  // Directional indicators: distinguishable from each other and from the
  // vessel status colours.
  static const wind = Color(0xFF42A5F5);
  static const wave = Color(0xFF1565C0);
  static const current = Color(0xFF0F766E);
}
