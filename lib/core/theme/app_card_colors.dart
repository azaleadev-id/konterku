import 'package:flutter/material.dart';

/// Soft card colors that complement the app's blue primary color.
abstract final class AppCardColors {
  static const blue = Color(0xFFEAF2FF);
  static const teal = Color(0xFFE6F7F5);
  static const violet = Color(0xFFF1ECFF);
  static const orange = Color(0xFFFFF1E5);
  static const green = Color(0xFFEAF7E9);
  static const rose = Color(0xFFFFEDF0);
  static const cyan = Color(0xFFE7F5FA);
  static const amber = Color(0xFFFFF6DE);
  static const indigo = Color(0xFFEBEEFF);
  static const slate = Color(0xFFF0F3F8);

  static const accents = <Color>[
    Color(0xFF2563EB),
    Color(0xFF14B8A6),
    Color(0xFF8B5CF6),
    Color(0xFFF97316),
    Color(0xFF22C55E),
    Color(0xFFF43F5E),
    Color(0xFF06B6D4),
    Color(0xFFF59E0B),
    Color(0xFF6366F1),
    Color(0xFF94A3B8),
  ];

  static const ink = Color(0xFF102033);

  static Color onAccent(Color color) =>
      color.computeLuminance() > 0.179 ? ink : Colors.white;

  static Color forKey(String key) {
    final value = key.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
    return accents[value % accents.length];
  }
}
