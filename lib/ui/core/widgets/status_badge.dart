import 'package:flutter/material.dart';

import '../../../domain/models/barang.dart';
import '../../../domain/models/peminjaman.dart';
import '../themes/app_colors.dart';
import '../themes/app_spacing.dart';

/// Badge status dengan ikon + teks.
///
/// Ikon dan teks disertakan agar status tidak hanya dibedakan dari warna
/// (ramah pengguna dengan gangguan penglihatan warna).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    required this.label,
    required this.warna,
    required this.ikon,
    super.key,
  });

  factory StatusBadge.barang(StatusBarang status) {
    final bool tersedia = status == StatusBarang.tersedia;
    return StatusBadge(
      label: status.label,
      warna: tersedia ? AppColors.success : AppColors.warning,
      ikon: tersedia ? Icons.check_circle_outline : Icons.schedule,
    );
  }

  factory StatusBadge.peminjaman(StatusPeminjaman status) {
    final (Color, IconData) gaya = switch (status) {
      StatusPeminjaman.menunggu => (AppColors.warning, Icons.schedule),
      StatusPeminjaman.disetujui => (AppColors.primary, Icons.task_alt),
      StatusPeminjaman.dipinjam => (AppColors.cyan, Icons.inventory_2_outlined),
      StatusPeminjaman.dikembalikan => (
        AppColors.success,
        Icons.assignment_turned_in_outlined,
      ),
      StatusPeminjaman.ditolak => (AppColors.danger, Icons.cancel_outlined),
      StatusPeminjaman.dibatalkan => (AppColors.muted, Icons.block_outlined),
      StatusPeminjaman.bentrok => (AppColors.danger, Icons.event_busy),
    };
    return StatusBadge(label: status.label, warna: gaya.$1, ikon: gaya.$2);
  }

  final String label;
  final Color warna;
  final IconData ikon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: warna.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: warna, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
