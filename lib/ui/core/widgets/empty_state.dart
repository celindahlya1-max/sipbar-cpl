import 'package:flutter/material.dart';

import '../themes/app_colors.dart';
import '../themes/app_spacing.dart';

/// Tampilan saat daftar data masih kosong.
///
/// Pesan menjelaskan langkah berikutnya supaya pengguna tidak bingung apakah
/// aplikasi rusak atau datanya memang belum ada.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.judul,
    required this.pesan,
    this.aksi,
    super.key,
  });

  final IconData icon;
  final String judul;
  final String pesan;
  final Widget? aksi;

  @override
  Widget build(BuildContext context) {
    final Widget? tombol = aksi;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 64, color: AppColors.muted),
            const SizedBox(height: AppSpacing.md),
            Text(
              judul,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            if (tombol != null) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              tombol,
            ],
          ],
        ),
      ),
    );
  }
}
