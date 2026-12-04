import 'package:flutter/material.dart';

import '../../../domain/models/barang.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/widgets/status_badge.dart';

IconData ikonKategori(KategoriBarang kategori) => switch (kategori) {
  KategoriBarang.elektronik => Icons.devices_other_outlined,
  KategoriBarang.ruangan => Icons.meeting_room_outlined,
  KategoriBarang.perlengkapan => Icons.handyman_outlined,
};

/// Kartu barang yang dipakai di beranda, kelola barang, dan hasil pencarian.
class BarangCard extends StatelessWidget {
  const BarangCard({required this.barang, this.onTap, this.onMore, super.key});

  final Barang barang;
  final VoidCallback? onTap;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Semantics(
      button: onTap != null,
      label:
          '${barang.nama}, ${barang.kategori.label}, ${barang.labelKetersediaan}',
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
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusCard,
                        ),
                      ),
                      child: Icon(
                        ikonKategori(barang.kategori),
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            barang.nama,
                            style: teks.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            barang.organisasi,
                            style: teks.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (onMore != null)
                      IconButton(
                        tooltip: 'Menu ${barang.nama}',
                        onPressed: onMore,
                        icon: const Icon(Icons.more_vert),
                      )
                    else
                      StatusBadge.barang(barang.status),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    _Label(
                      teks: barang.kategori.label,
                      ikon: ikonKategori(barang.kategori),
                    ),
                    _Label(
                      teks: 'Kondisi ${barang.kondisi.label}',
                      ikon: Icons.build_outlined,
                    ),
                    if (onMore != null) StatusBadge.barang(barang.status),
                    if (!barang.isSynced)
                      const _Label(
                        teks: 'Belum sinkron',
                        ikon: Icons.cloud_upload_outlined,
                        warna: AppColors.warning,
                      ),
                  ],
                ),
                if (barang.deskripsi.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    barang.deskripsi,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: teks.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({
    required this.teks,
    required this.ikon,
    this.warna = AppColors.textSecondary,
  });

  final String teks;
  final IconData ikon;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: warna.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(ikon, size: 14, color: warna),
          const SizedBox(width: AppSpacing.xs),
          Text(
            teks,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: warna),
          ),
        ],
      ),
    );
  }
}
