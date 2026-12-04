import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/app_failure.dart';
import '../../../core/utils/date_helper.dart';
import '../../../data/providers.dart';
import '../../../domain/models/barang.dart';
import '../../../domain/models/peminjaman.dart';
import '../../../domain/models/session.dart';
import '../../../domain/models/sync_outcome.dart';
import '../../../routing/app_router.dart';
import '../../auth/view_models/session_controller.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/view_models/sync_controller.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/info_row.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/sync_status.dart';
import '../view_models/beranda_view_model.dart';
import '../view_models/detail_barang_view_model.dart';
import '../widgets/barang_card.dart';

/// Detail satu barang beserta jadwal aktif dan aksi sesuai peran.
class DetailBarangScreen extends ConsumerWidget {
  const DetailBarangScreen({required this.barangId, super.key});

  final String barangId;

  Future<void> _segarkan(WidgetRef ref) async {
    final SyncOutcome? hasil = await ref
        .read(syncProvider.notifier)
        .sinkronkan();
    ref.invalidate(barangDetailProvider(barangId));
    ref.invalidate(jadwalBarangProvider(barangId));
    if (hasil != null) {
      ref.invalidate(berandaViewModelProvider);
    }
  }

  Future<void> _sinkronManual(BuildContext context, WidgetRef ref) async {
    final SyncOutcome? hasil = await ref
        .read(syncProvider.notifier)
        .sinkronkan();
    if (!context.mounted) {
      return;
    }
    ref.invalidate(barangDetailProvider(barangId));
    ref.invalidate(jadwalBarangProvider(barangId));
    tampilkanHasilSinkron(context, hasil);
  }

  Future<void> _hapus(
    BuildContext context,
    WidgetRef ref,
    Barang barang,
  ) async {
    final bool? setuju = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Hapus barang?'),
        content: Text(
          '${barang.nama} akan dihapus dari inventaris. Riwayat peminjaman '
          'tetap tersimpan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (setuju != true || !context.mounted) {
      return;
    }
    try {
      await ref.read(repositoryProvider).hapusBarang(barang.id);
      if (!context.mounted) {
        return;
      }
      ref.invalidate(berandaViewModelProvider);
      ref.invalidate(barangDetailProvider(barang.id));
      final SyncOutcome? hasil = await sinkronSetelahPerubahan(context, ref);
      if (!context.mounted) {
        return;
      }
      tampilkanHasilSinkron(context, hasil);
      context.pop();
    } catch (error) {
      if (context.mounted) {
        tampilkanError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Barang?> asyncBarang = ref.watch(
      barangDetailProvider(barangId),
    );
    final AsyncValue<List<Peminjaman>> asyncJadwal = ref.watch(
      jadwalBarangProvider(barangId),
    );
    final Session? sesi = ref.watch(sessionProvider).value;
    final bool pengelola = sesi?.peran.adalahPengelola ?? false;
    final Barang? barang = asyncBarang.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Barang'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Sinkronkan data',
            onPressed: () => _sinkronManual(context, ref),
            icon: const Icon(Icons.sync),
          ),
          if (pengelola && barang != null)
            IconButton(
              tooltip: 'Ubah barang',
              onPressed: () => context.push(Rute.ubahBarangPath(barang.id)),
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      bottomNavigationBar: barang == null || barang.isDeleted
          ? null
          : _BilahAksi(
              barang: barang,
              pengelola: pengelola,
              onAjukan: () =>
                  context.push(Rute.ajukanPeminjamanPath(barang.id)),
              onUbah: () => context.push(Rute.ubahBarangPath(barang.id)),
              onHapus: () => _hapus(context, ref, barang),
            ),
      body: asyncBarang.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (Object error, StackTrace jejak) => EmptyState(
          icon: Icons.error_outline,
          judul: 'Gagal memuat barang',
          pesan: error is AppFailure
              ? error.message
              : 'Data barang tidak dapat dibaca dari perangkat.',
          aksi: FilledButton(
            onPressed: () => ref.invalidate(barangDetailProvider(barangId)),
            child: const Text('Coba lagi'),
          ),
        ),
        data: (Barang? item) {
          if (item == null || item.isDeleted) {
            return EmptyState(
              icon: Icons.inventory_2_outlined,
              judul: 'Barang tidak tersedia',
              pesan: 'Barang ini sudah dihapus atau tidak ditemukan.',
              aksi: FilledButton(
                onPressed: () => context.go(Rute.beranda),
                child: const Text('Kembali ke beranda'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () => _segarkan(ref),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                _KepalaBarang(barang: item),
                const SizedBox(height: AppSpacing.md),
                _KartuInformasi(barang: item),
                if (item.deskripsi.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  _KartuDeskripsi(deskripsi: item.deskripsi),
                ],
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(
                  judul: 'Jadwal aktif',
                  aksi: pengelola
                      ? TextButton(
                          onPressed: () => context.go(Rute.kelolaPeminjaman),
                          child: const Text('Verifikasi'),
                        )
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                asyncJadwal.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  error: (Object error, StackTrace jejak) => Text(
                    'Jadwal tidak dapat dimuat.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.danger),
                  ),
                  data: (List<Peminjaman> daftar) {
                    final List<Peminjaman> aktif = daftar
                        .where(
                          (Peminjaman item) =>
                              item.status == StatusPeminjaman.menunggu ||
                              item.status == StatusPeminjaman.disetujui ||
                              item.status == StatusPeminjaman.dipinjam ||
                              item.status == StatusPeminjaman.bentrok,
                        )
                        .toList(growable: false);
                    if (aktif.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusCard,
                          ),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.event_available_outlined,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Belum ada jadwal aktif. Barang siap '
                                'diajukan.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return Column(
                      children: <Widget>[
                        for (final Peminjaman item in aktif)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: _BarisJadwal(
                              peminjaman: item,
                              tampilkanPemohon: pengelola,
                              onTap: pengelola
                                  ? () => context.push(
                                      Rute.peminjamanDetailPath(item.id),
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: Text(
                    'Terakhir diperbarui '
                    '${DateHelper.formatWaktu(item.updatedAt)}',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KepalaBarang extends StatelessWidget {
  const _KepalaBarang({required this.barang});

  final Barang barang;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                ),
                child: Icon(
                  ikonKategori(barang.kategori),
                  size: 30,
                  color: AppColors.surface,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      barang.nama,
                      style: teks.headlineSmall?.copyWith(
                        color: AppColors.surface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      barang.organisasi,
                      style: teks.bodySmall?.copyWith(
                        color: AppColors.surface.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              _LabelTerang(teks: barang.kategori.label),
              _LabelTerang(teks: 'Kondisi ${barang.kondisi.label}'),
              _LabelTerang(
                teks: barang.status.label,
                ikon: barang.status == StatusBarang.tersedia
                    ? Icons.check_circle_outline
                    : Icons.schedule,
              ),
              if (!barang.isSynced)
                const _LabelTerang(
                  teks: 'Belum sinkron',
                  ikon: Icons.cloud_upload_outlined,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LabelTerang extends StatelessWidget {
  const _LabelTerang({required this.teks, this.ikon});

  final String teks;
  final IconData? ikon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (ikon != null) ...<Widget>[
            Icon(ikon, size: 14, color: AppColors.surface),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            teks,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.surface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuInformasi extends StatelessWidget {
  const _KartuInformasi({required this.barang});

  final Barang barang;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Informasi inventaris',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            InfoRow(
              ikon: Icons.category_outlined,
              label: 'Kategori',
              nilai: barang.kategori.label,
            ),
            InfoRow(
              ikon: Icons.build_outlined,
              label: 'Kondisi',
              nilai: barang.kondisi.label,
            ),
            InfoRow(
              ikon: Icons.groups_outlined,
              label: 'Organisasi',
              nilai: barang.organisasi,
            ),
            InfoRow(
              ikon: Icons.inventory_2_outlined,
              label: 'Status',
              nilai: barang.status.label,
              warnaNilai: barang.status == StatusBarang.tersedia
                  ? AppColors.success
                  : AppColors.warning,
            ),
            InfoRow(
              ikon: Icons.update,
              label: 'Diperbarui',
              nilai: DateHelper.formatWaktu(barang.updatedAt),
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuDeskripsi extends StatelessWidget {
  const _KartuDeskripsi({required this.deskripsi});

  final String deskripsi;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Deskripsi',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              deskripsi,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _BilahAksi extends StatelessWidget {
  const _BilahAksi({
    required this.barang,
    required this.pengelola,
    required this.onAjukan,
    required this.onUbah,
    required this.onHapus,
  });

  final Barang barang;
  final bool pengelola;
  final VoidCallback onAjukan;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  @override
  Widget build(BuildContext context) {
    final bool tersedia = barang.status == StatusBarang.tersedia;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: pengelola
            ? Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onUbah,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Ubah Barang'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.outlined(
                    tooltip: 'Hapus barang',
                    onPressed: onHapus,
                    color: AppColors.danger,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: tersedia ? onAjukan : null,
                    icon: const Icon(Icons.add_task_outlined),
                    label: Text(
                      tersedia ? 'Ajukan Peminjaman' : 'Barang Sedang Dipinjam',
                    ),
                  ),
                  if (!tersedia) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Barang dapat diajukan lagi setelah dikembalikan.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _BarisJadwal extends StatelessWidget {
  const _BarisJadwal({
    required this.peminjaman,
    required this.tampilkanPemohon,
    this.onTap,
  });

  final Peminjaman peminjaman;
  final bool tampilkanPemohon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${DateHelper.formatTanggal(peminjaman.tanggalPinjam)} – '
                      '${DateHelper.formatTanggal(peminjaman.tanggalKembali)}',
                      style: teks.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (tampilkanPemohon) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        '${peminjaman.peminjamNama} • '
                        '${peminjaman.peminjamNim}',
                        style: teks.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge.peminjaman(peminjaman.status),
            ],
          ),
        ),
      ),
    );
  }
}
