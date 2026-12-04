import 'package:flutter/material.dart';

import '../../../core/utils/date_helper.dart';
import '../../../domain/models/peminjaman.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/widgets/status_badge.dart';

/// Kartu ringkas satu pengajuan peminjaman.
class PeminjamanCard extends StatelessWidget {
  const PeminjamanCard({
    required this.peminjaman,
    this.tampilkanPemohon = false,
    this.onTap,
    super.key,
  });

  final Peminjaman peminjaman;
  final bool tampilkanPemohon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    final String rentang =
        '${DateHelper.formatTanggal(peminjaman.tanggalPinjam)} – '
        '${DateHelper.formatTanggal(peminjaman.tanggalKembali)}';
    return Semantics(
      button: onTap != null,
      label:
          '${peminjaman.barangNama}, ${peminjaman.status.label}, $rentang'
          '${tampilkanPemohon ? ', pemohon ${peminjaman.peminjamNama}' : ''}',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        peminjaman.barangNama,
                        style: teks.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusBadge.peminjaman(peminjaman.status),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  rentang,
                  style: teks.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (tampilkanPemohon) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${peminjaman.peminjamNama} • ${peminjaman.peminjamNim}',
                    style: teks.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    _Mini(
                      ikon: Icons.business_outlined,
                      teks: peminjaman.organisasi.isEmpty
                          ? 'Tanpa organisasi'
                          : peminjaman.organisasi,
                    ),
                    if (peminjaman.terlambat)
                      const _Mini(
                        ikon: Icons.warning_amber_outlined,
                        teks: 'Terlambat',
                        warna: AppColors.danger,
                      ),
                    if (!peminjaman.isSynced)
                      const _Mini(
                        ikon: Icons.cloud_upload_outlined,
                        teks: 'Belum sinkron',
                        warna: AppColors.warning,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({
    required this.ikon,
    required this.teks,
    this.warna = AppColors.textSecondary,
  });

  final IconData ikon;
  final String teks;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(ikon, size: 14, color: warna),
        const SizedBox(width: AppSpacing.xs),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 230),
          child: Text(
            teks,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: warna),
          ),
        ),
      ],
    );
  }
}
