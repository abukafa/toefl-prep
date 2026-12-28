import 'package:flutter/material.dart';

/// Palet warna utama Toefly yang diturunkan dari mockup-toefly.jpeg.
abstract final class AppColors {
  static const Color primaryTeal = Color(0xFF0D9488);
  static const Color primaryTealDark = Color(0xFF0F766E);
  static const Color primaryTealSoft = Color(0xFFCCFBF1);

  static const Color accentLime = Color(0xFF84CC16);
  static const Color accentLimeSoft = Color(0xFFA3E635);
  static const Color accentLimeBg = Color(0xFFF7FEE7);

  static const Color surfaceBg = Color(0xFFF4F9F9);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color borderSubtle = Color(0xFFE2E8F0);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);

  static const Color successEmerald = Color(0xFF10B981);
  static const Color successBg = Color(0xFFECFDF5);

  static const Color errorCoral = Color(0xFFEF4444);
  static const Color errorBg = Color(0xFFFEF2F2);

  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color warningBg = Color(0xFFFFFBEB);
}

/// Skala jarak (spacing) standar aplikasi.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

/// Skala radius sudut standar aplikasi.
abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 20;
  static const double pill = 999;
}

/// Ukuran komponen dan ikon standar agar konsisten tanpa hardcode.
abstract final class AppSizes {
  static const double borderThin = 1;
  static const double borderMedium = 1.5;
  static const double buttonHeight = 52;
  static const double progressBarHeight = 8;
  static const double optionKeySize = 28;
  static const double playButtonSize = 40;
  static const double iconSm = 16;
  static const double iconMd = 20;
  static const double iconLg = 24;
  static const double waveformHeight = 32;
}

/// Skala ukuran font dan tipografi dasar.
abstract final class AppFontSizes {
  static const double xs = 11;
  static const double sm = 12;
  static const double md = 14;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}

/// Efek bayangan halus untuk kartu dan elemen mengambang.
abstract final class AppShadows {
  static const List<BoxShadow> subtleCard = [
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x050F172A),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];
}
