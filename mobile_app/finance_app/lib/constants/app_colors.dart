import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF1D9E75);
  static const Color primaryLight = Color(0xFF4DB896);
  static const Color primaryDark = Color(0xFF0F6E56);
  static const Color secondary = Color(0xFF534AB7);
  static const Color background = Color(0xFFF5F5F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFF9800);
  static const Color error = Color(0xFFF44336);
  static const Color info = Color(0xFF2196F3);
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textHint = Color(0xFFBDBDBD);
  static const Color food = Color(0xFFFF5722);
  static const Color transport = Color(0xFF2196F3);
  static const Color shopping = Color(0xFF9C27B0);
  static const Color entertainment = Color(0xFFFF9800);
  static const Color health = Color(0xFF4CAF50);
  static const Color education = Color(0xFF00BCD4);
  static const Color other = Color(0xFF9E9E9E);

  static Color getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return food;
      case 'transport':
        return transport;
      case 'shopping':
        return shopping;
      case 'entertainment':
        return entertainment;
      case 'health':
        return health;
      case 'education':
        return education;
      default:
        return other;
    }
  }
}
