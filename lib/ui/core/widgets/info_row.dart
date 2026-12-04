import 'package:flutter/material.dart';

import '../themes/app_colors.dart';
import '../themes/app_spacing.dart';

/// Baris label-nilai yang konsisten di detail barang/peminjaman/profil.
class InfoRow extends StatelessWidget {
  const InfoRow({
    required this.ikon,
    required this.label,
    required this.nilai,
    this.warnaNilai,
    super.key,
  });

  final IconData ikon;
  final String label;
  final String nilai;
  final Color? warnaNilai;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(ikon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: teks.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 3,
            child: Text(
              nilai,
              textAlign: TextAlign.end,
              style: teks.bodySmall?.copyWith(
                color: warnaNilai ?? AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Judul bagian dengan aksi opsional.
class SectionHeader extends StatelessWidget {
  const SectionHeader({required this.judul, this.aksi, super.key});

  final String judul;
  final Widget? aksi;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            judul,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        ?aksi,
      ],
    );
  }
}
