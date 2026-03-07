import 'package:flutter/material.dart';

class AppColors {
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color bgWhite = Color(0xFFFFFFFF);
  
  static const Color primaryBase = Color(0xFF0EA5E9);
  static const Color primaryHover = Color(0xFF0284C7);
  static const Color primaryGlow = Color(0x660EA5E9); // rgba(14, 165, 233, 0.4) ~ 40%

  static const Color secondaryBase = Color(0xFF334155);
  static const Color secondaryHover = Color(0xFF0F172A);

  static const Color dangerBase = Color(0xFFEF4444);
  static const Color warningBase = Color(0xFFF59E0B);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color surface = Color(0xCCFFFFFF); // rgba(255, 255, 255, 0.8)
  static const Color border = Color(0x140F172A); // rgba(15, 23, 42, 0.08)
  static const Color borderFocus = Color(0x800ea5e9); // rgba(14, 165, 233, 0.5)

  // Gradients
  static const LinearGradient textGradient = LinearGradient(
    colors: [Color(0xFF34D399), Color(0xFF10B981)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient textGradientBlue = LinearGradient(
    colors: [Color(0xFF60A5FA), Color(0xFF3B82F6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
