import 'package:flutter/material.dart';

/// Palet warna SIPBAR CPL.
///
/// Widget tidak boleh menulis `Color(0x...)` atau `Colors.*` langsung; semua
/// warna diambil dari sini agar konsisten dan mudah diganti.
class AppColors {
  const AppColors._();

  static const Color primary = Color(0xFF2563EB);
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color cyan = Color(0xFF22D3EE);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFDC2626);

  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF1F5F9);

  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color muted = Color(0xFF94A3B8);
  static const Color border = Color(0xFFE2E8F0);

  /// Warna teks/ikon di atas bidang berwarna primer.
  static const Color onPrimary = Color(0xFFFFFFFF);
}
