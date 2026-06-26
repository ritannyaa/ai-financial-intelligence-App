import 'package:flutter/material.dart';

/// Modern dark theme with green accents - like banking apps
class AppColors {
  AppColors._();

  // Primary green - like Cred, Jupiter, FamPay
  static const Color primary = Color(0xFF00D27A);
  static const Color primaryDark = Color(0xFF00A862);
  static const Color primaryLight = Color(0xFF4DE3A8);

  // Backgrounds - almost black
  static const Color background = Color(0xFF0F1419);
  static const Color surface = Color(0xFF1A1F26);
  static const Color cardBackground = Color(0xFF1F252D);
  static const Color elevated = Color(0xFF252B33);

  // Text
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA0A0A8);
  static const Color textHint = Color(0xFF6B6B73);
  static const Color textOnPrimary = Color(0xFF0F1419);

  // Status colors
  static const Color success = Color(0xFF00D27A);
  static const Color warning = Color(0xFFFFB800);
  static const Color error = Color(0xFFFF4D6D);
  static const Color info = Color(0xFF4D8FFF);

  // Category colors
  static const Color food = Color(0xFFFF6B6B);
  static const Color transport = Color(0xFF4D8FFF);
  static const Color shopping = Color(0xFFB983FF);
  static const Color entertainment = Color(0xFFFFB800);
  static const Color health = Color(0xFF00D27A);
  static const Color education = Color(0xFF00D9E0);
  static const Color other = Color(0xFFA0A0A8);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF00D27A), Color(0xFF00A862)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF1F252D), Color(0xFF252B33)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Borders
  static const Color border = Color(0xFF2E3540);
  static const Color borderFocus = Color(0xFF00D27A);
  static const Color divider = Color(0xFF252B33);

  static Color getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food': return food;
      case 'transport': return transport;
      case 'shopping': return shopping;
      case 'entertainment': return entertainment;
      case 'health': return health;
      case 'education': return education;
      default: return other;
    }
  }
}
