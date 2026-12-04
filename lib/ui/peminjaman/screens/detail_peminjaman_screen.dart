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
import '../../barang/view_models/beranda_view_model.dart';
import '../../barang/view_models/detail_barang_view_model.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/view_models/sync_controller.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/info_row.dart';
import '../../core/widgets/status_badge.dart';
import '../../core/widgets/sync_status.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../view_models/peminjaman_detail_view_model.dart';
import '../view_models/peminjaman_list_view_model.dart';

/// Detail pengajuan dan pusat tindakan verifikasi/pembatalan.
class DetailPeminjamanScreen extends ConsumerStatefulWidget {
  const DetailPeminjamanScreen({required this.peminjamanId, super.key});

  final String peminjamanId;

  @override
  ConsumerState<DetailPeminjamanScreen> createState() =>
      _DetailPeminjamanScreenState();
}

class _DetailPeminjamanScreenState
    extends ConsumerState<DetailPeminjamanScreen> {
  bool _sedangProses = false;

  void _invalidasi(Peminjaman item) {
    ref.invalidate(peminjamanDetailProvider(widget.peminjamanId));
    ref.invalidate(peminjamanListProvider);
    ref.invalidate(dashboardViewModelProvider);
    ref.invalidate(berandaViewModelProvider);
    ref.invalidate(barangDetailProvider(item.barangId));
    ref.invalidate(jadwalBarangProvider(item.barangId));
  }

  Future<void> _jalankan(Peminjaman item, Future<void> Function() aksi) async {
    if (_sedangProses) {
      return;
    }
    setState(() => _sedangProses = true);
    try {
      await aksi();
      if (!mounted) {
        return;
      }
      _invalidasi(item);
      final SyncOutcome? hasil = await sinkronSetelahPerubahan(context, ref);
      if (!mounted) {
        return;
      }
      _invalidasi(item);
      tampilkanHasilSinkron(context, hasil);
    } catch (error) {
      if (mounted) {
        tampilkanError(context, error);
      }
    } finally {
      if (mounted) {
        setState(() => _sedangProses = false);
      }
    }
  }

  Future<bool> _konfirmasi({
    required String judul,
    required String pesan,
    required String aksi,
    bool destruktif = false,
  }) async {
    final bool? setuju = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(judul),
        content: Text(pesan),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: destruktif
                ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(aksi),
          ),
        ],
      ),
    );
    return setuju ?? false;
  }

  Future<String?> _dialogAlasan({
    required String judul,
    required String aksi,
    required String petunjuk,
  }) {
    return showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) =>
          _DialogAlasan(judul: judul, aksi: aksi, petunjuk: petunjuk),
    );
  }

  Future<void> _setujui(Peminjaman item) async {
    final bool setuju = await _konfirmasi(
      judul: 'Setujui pengajuan?',
      pesan:
          'Jadwal ${DateHelper.formatTanggal(item.tanggalPinjam)} – '
          '${DateHelper.formatTanggal(item.tanggalKembali)} akan dikunci untuk '
          '${item.peminjamNama}.',
      aksi: 'Setujui',
    );
    if (!setuju || !mounted) {
      return;
    }
    await _jalankan(
      item,
      () => ref
          .read(repositoryProvider)
          .ubahStatusPeminjaman(
            id: item.id,
            status: StatusPeminjaman.disetujui,
          ),
    );
  }

  Future<void> _tolak(Peminjaman item) async {
    final String? alasan = await _dialogAlasan(
      judul: 'Tolak pengajuan',
      aksi: 'Tolak',
      petunjuk: 'Jelaskan alasan penolakan agar peminjam dapat memperbaiki.',
    );
    if (alasan == null || !mounted) {
      return;
    }
    await _jalankan(
      item,
      () => ref
          .read(repositoryProvider)
          .ubahStatusPeminjaman(
            id: item.id,
            status: StatusPeminjaman.ditolak,
            alasan: alasan,
          ),
    );
  }

  Future<void> _serahkan(Peminjaman item) async {
    final bool setuju = await _konfirmasi(
      judul: 'Serahkan barang?',
      pesan:
          'Status barang akan berubah menjadi Dipinjam dan pengajuan menjadi '
          'Dipinjam.',
      aksi: 'Serahkan',
    );
    if (!setuju || !mounted) {
      return;
    }
    await _jalankan(
      item,
      () => ref
          .read(repositoryProvider)
          .ubahStatusPeminjaman(id: item.id, status: StatusPeminjaman.dipinjam),
    );
  }

  Future<void> _kembalikan(Peminjaman item) async {
    final bool setuju = await _konfirmasi(
      judul: 'Tandai dikembalikan?',
      pesan:
          'Barang akan kembali berstatus Tersedia setelah pengembalian ini '
          'dicatat.',
      aksi: 'Dikembalikan',
    );
    if (!setuju || !mounted) {
      return;
    }
    await _jalankan(
      item,
      () => ref
          .read(repositoryProvider)
          .ubahStatusPeminjaman(
            id: item.id,
            status: StatusPeminjaman.dikembalikan,
          ),
    );
  }

  Future<void> _batalkan(Peminjaman item) async {
    final bool setuju = await _konfirmasi(
      judul: 'Batalkan pengajuan?',
      pesan: 'Pengajuan akan ditutup. Peminjam dapat mengajukan jadwal baru.',
      aksi: 'Batalkan',
      destruktif: true,
    );
    if (!setuju || !mounted) {
      return;
    }
    await _jalankan(
      item,
      () => ref.read(repositoryProvider).batalkanPeminjaman(item.id),
    );
  }

  Future<void> _hapus(Peminjaman item) async {
    final bool setuju = await _konfirmasi(
      judul: 'Hapus dari riwayat?',
      pesan:
          'Pengajuan akan dihapus dari daftar dan server. Tindakan ini tidak '
          'dapat dibatalkan.',
      aksi: 'Hapus',
      destruktif: true,
    );
    if (!setuju || !mounted) {
      return;
    }
    setState(() => _sedangProses = true);
    try {
      await ref.read(repositoryProvider).hapusPeminjaman(item.id);
      if (!mounted) {
        return;
      }
      _invalidasi(item);
      final SyncOutcome? hasil = await sinkronSetelahPerubahan(context, ref);
      if (!mounted) {
        return;
      }
      _invalidasi(item);
      tampilkanHasilSinkron(context, hasil);
      context.pop();
    } catch (error) {
      if (mounted) {
        tampilkanError(context, error);
        setState(() => _sedangProses = false);
      }
    }
  }

  bool _punyaAkses(Session? sesi, Peminjaman item) {
    if (sesi == null) {
      return false;
    }
    return sesi.peran.adalahPengelola || sesi.nim == item.peminjamNim;
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<Peminjaman?> asyncItem = ref.watch(
      peminjamanDetailProvider(widget.peminjamanId),
    );
    final Peminjaman? item = asyncItem.value;
    final Session? sesi = ref.watch(sessionProvider).value;
    final bool pengelola = sesi?.peran.adalahPengelola ?? false;
    final bool bolehLihat = item != null && _punyaAkses(sesi, item);
    final AsyncValue<Barang?> asyncBarang = item == null
        ? const AsyncData<Barang?>(null)
        : ref.watch(barangDetailProvider(item.barangId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Peminjaman'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Sinkronkan data',
            onPressed: item == null || _sedangProses
                ? null
                : () async {
                    final SyncOutcome? hasil = await ref
                        .read(syncProvider.notifier)
                        .sinkronkan();
                    if (!context.mounted) {
                      return;
                    }
                    _invalidasi(item);
                    tampilkanHasilSinkron(context, hasil);
                  },
            icon: const Icon(Icons.sync),
          ),
          if (pengelola && item != null)
            PopupMenuButton<String>(
              tooltip: 'Menu peminjaman',
              enabled: !_sedangProses,
              onSelected: (String nilai) {
                if (nilai == 'hapus') {
                  _hapus(item);
                }
              },
              itemBuilder: (BuildContext menuContext) =>
                  <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'hapus',
                      enabled: item.status != StatusPeminjaman.dipinjam,
                      child: const Text('Hapus dari riwayat'),
                    ),
                  ],
            ),
        ],
      ),
      bottomNavigationBar: item == null || !bolehLihat
          ? null
          : _BilahAksiPeminjaman(
              peminjaman: item,
              pengelola: pengelola,
              proses: _sedangProses,
              onUbahJadwal: () =>
                  context.push(Rute.ubahPeminjamanPath(item.id)),
              onBatalkan: () => _batalkan(item),
              onSetujui: () => _setujui(item),
              onTolak: () => _tolak(item),
              onSerahkan: () => _serahkan(item),
              onKembalikan: () => _kembalikan(item),
              onAjukanLagi: () =>
                  context.push(Rute.ajukanPeminjamanPath(item.barangId)),
            ),
      body: asyncItem.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (Object error, StackTrace jejak) => EmptyState(
          icon: Icons.error_outline,
          judul: 'Gagal memuat peminjaman',
          pesan: error is AppFailure
              ? error.message
              : 'Pengajuan tidak dapat dibaca dari perangkat.',
          aksi: FilledButton(
            onPressed: () =>
                ref.invalidate(peminjamanDetailProvider(widget.peminjamanId)),
            child: const Text('Coba lagi'),
          ),
        ),
        data: (Peminjaman? data) {
          if (data == null || data.isDeleted) {
            return const EmptyState(
              icon: Icons.assignment_outlined,
              judul: 'Peminjaman tidak ditemukan',
              pesan: 'Pengajuan sudah dihapus atau tidak tersedia.',
            );
          }
          if (!bolehLihat) {
            return const EmptyState(
              icon: Icons.lock_outline,
              judul: 'Akses ditolak',
              pesan: 'Anda tidak memiliki akses ke pengajuan ini.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              final SyncOutcome? hasil = await ref
                  .read(syncProvider.notifier)
                  .sinkronkan();
              if (!context.mounted) {
                return;
              }
              _invalidasi(data);
              if (hasil != null && hasil.offline) {
                tampilkanHasilSinkron(context, hasil);
              }
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                _KepalaPeminjaman(
                  peminjaman: data,
                  tampilkanPemohon: pengelola,
                ),
                if (data.status == StatusPeminjaman.bentrok) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  _KartuPeringatan(
                    judul: 'Jadwal bentrok',
                    pesan:
                        data.alasanPenolakan ??
                        'Server menolak jadwal ini karena sudah dipakai '
                            'pengajuan lain.',
                    warna: AppColors.danger,
                    ikon: Icons.event_busy_outlined,
                  ),
                ] else if (data.status == StatusPeminjaman.ditolak &&
                    (data.alasanPenolakan ?? '').isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  _KartuPeringatan(
                    judul: 'Pengajuan ditolak',
                    pesan: data.alasanPenolakan!,
                    warna: AppColors.danger,
                    ikon: Icons.cancel_outlined,
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(judul: 'Rincian pengajuan'),
                const SizedBox(height: AppSpacing.sm),
                _KartuRincian(peminjaman: data, tampilkanPemohon: pengelola),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(judul: 'Barang'),
                const SizedBox(height: AppSpacing.sm),
                asyncBarang.when(
                  loading: () => const Card(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  ),
                  error: (Object error, StackTrace jejak) =>
                      _KartuBarangRingkas(peminjaman: data),
                  data: (Barang? barang) => _KartuBarangRingkas(
                    peminjaman: data,
                    barang: barang,
                    onTap: barang == null || barang.isDeleted
                        ? null
                        : () => context.push(Rute.detailBarangPath(barang.id)),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Dibuat ${DateHelper.formatWaktu(data.createdAt)} • '
                  'Diperbarui ${DateHelper.formatWaktu(data.updatedAt)}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _KepalaPeminjaman extends StatelessWidget {
  const _KepalaPeminjaman({
    required this.peminjaman,
    required this.tampilkanPemohon,
  });

  final Peminjaman peminjaman;
  final bool tampilkanPemohon;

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
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.assignment_outlined,
                  color: AppColors.surface,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      peminjaman.barangNama,
                      style: teks.titleLarge?.copyWith(
                        color: AppColors.surface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (tampilkanPemohon) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        '${peminjaman.peminjamNama} • '
                        '${peminjaman.peminjamNim}',
                        style: teks.bodySmall?.copyWith(
                          color: AppColors.surface.withValues(alpha: 0.82),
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
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              const Icon(
                Icons.date_range_outlined,
                size: 16,
                color: AppColors.surface,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '${DateHelper.formatTanggal(peminjaman.tanggalPinjam)} – '
                  '${DateHelper.formatTanggal(peminjaman.tanggalKembali)}',
                  style: teks.bodySmall?.copyWith(
                    color: AppColors.surface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (!peminjaman.isSynced)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  ),
                  child: Text(
                    'Belum sinkron',
                    style: teks.labelSmall?.copyWith(color: AppColors.surface),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KartuPeringatan extends StatelessWidget {
  const _KartuPeringatan({
    required this.judul,
    required this.pesan,
    required this.warna,
    required this.ikon,
  });

  final String judul;
  final String pesan;
  final Color warna;
  final IconData ikon;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: warna.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(ikon, color: warna, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  judul,
                  style: teks.labelLarge?.copyWith(
                    color: warna,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pesan,
                  style: teks.bodySmall?.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuRincian extends StatelessWidget {
  const _KartuRincian({
    required this.peminjaman,
    required this.tampilkanPemohon,
  });

  final Peminjaman peminjaman;
  final bool tampilkanPemohon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: <Widget>[
            if (tampilkanPemohon)
              InfoRow(
                ikon: Icons.person_outline,
                label: 'Pemohon',
                nilai:
                    '${peminjaman.peminjamNama}\n'
                    '${peminjaman.peminjamNim}',
              ),
            InfoRow(
              ikon: Icons.badge_outlined,
              label: 'NIM',
              nilai: peminjaman.peminjamNim,
            ),
            InfoRow(
              ikon: Icons.groups_outlined,
              label: 'Organisasi',
              nilai: peminjaman.organisasi.isEmpty
                  ? 'Tidak dicantumkan'
                  : peminjaman.organisasi,
            ),
            InfoRow(
              ikon: Icons.notes_outlined,
              label: 'Keperluan',
              nilai: peminjaman.keperluan,
            ),
            if (peminjaman.catatan.isNotEmpty)
              InfoRow(
                ikon: Icons.sticky_note_2_outlined,
                label: 'Catatan',
                nilai: peminjaman.catatan,
              ),
            InfoRow(
              ikon: Icons.event_outlined,
              label: 'Tanggal pinjam',
              nilai: DateHelper.formatTanggal(peminjaman.tanggalPinjam),
            ),
            InfoRow(
              ikon: Icons.event_available_outlined,
              label: 'Tanggal kembali',
              nilai: DateHelper.formatTanggal(peminjaman.tanggalKembali),
              warnaNilai: peminjaman.terlambat ? AppColors.danger : null,
            ),
            InfoRow(
              ikon: Icons.hourglass_bottom_outlined,
              label: 'Durasi',
              nilai:
                  '${peminjaman.tanggalKembali.difference(peminjaman.tanggalPinjam).inDays + 1} hari',
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuBarangRingkas extends StatelessWidget {
  const _KartuBarangRingkas({
    required this.peminjaman,
    this.barang,
    this.onTap,
  });

  final Peminjaman peminjaman;
  final Barang? barang;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    final Barang? data = barang;
    final bool dihapus = data == null || data.isDeleted;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  color: dihapus ? AppColors.muted : AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      data?.nama ?? peminjaman.barangNama,
                      style: teks.bodyMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dihapus
                          ? 'Barang sudah dihapus dari inventaris'
                          : '${data.kategori.label} • ${data.organisasi}',
                      style: teks.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!dihapus) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                StatusBadge.barang(data.status),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BilahAksiPeminjaman extends StatelessWidget {
  const _BilahAksiPeminjaman({
    required this.peminjaman,
    required this.pengelola,
    required this.proses,
    required this.onUbahJadwal,
    required this.onBatalkan,
    required this.onSetujui,
    required this.onTolak,
    required this.onSerahkan,
    required this.onKembalikan,
    required this.onAjukanLagi,
  });

  final Peminjaman peminjaman;
  final bool pengelola;
  final bool proses;
  final VoidCallback onUbahJadwal;
  final VoidCallback onBatalkan;
  final VoidCallback onSetujui;
  final VoidCallback onTolak;
  final VoidCallback onSerahkan;
  final VoidCallback onKembalikan;
  final VoidCallback onAjukanLagi;

  Widget _duaAksi({required Widget kiri, required Widget kanan}) {
    return Row(
      children: <Widget>[
        Expanded(child: kiri),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: kanan),
      ],
    );
  }

  List<Widget> _isiAksi(BuildContext context) {
    if (pengelola) {
      return switch (peminjaman.status) {
        StatusPeminjaman.menunggu => <Widget>[
          _duaAksi(
            kiri: OutlinedButton.icon(
              onPressed: proses ? null : onTolak,
              icon: const Icon(Icons.close),
              label: const Text('Tolak'),
            ),
            kanan: FilledButton.icon(
              onPressed: proses ? null : onSetujui,
              icon: const Icon(Icons.check),
              label: const Text('Setujui'),
            ),
          ),
        ],
        StatusPeminjaman.disetujui => <Widget>[
          _duaAksi(
            kiri: OutlinedButton.icon(
              onPressed: proses ? null : onBatalkan,
              icon: const Icon(Icons.block_outlined),
              label: const Text('Batalkan'),
            ),
            kanan: FilledButton.icon(
              onPressed: proses ? null : onSerahkan,
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('Serahkan'),
            ),
          ),
        ],
        StatusPeminjaman.dipinjam => <Widget>[
          FilledButton.icon(
            onPressed: proses ? null : onKembalikan,
            icon: const Icon(Icons.assignment_turned_in_outlined),
            label: const Text('Tandai Dikembalikan'),
          ),
        ],
        StatusPeminjaman.bentrok => <Widget>[
          _duaAksi(
            kiri: OutlinedButton.icon(
              onPressed: proses ? null : onBatalkan,
              icon: const Icon(Icons.block_outlined),
              label: const Text('Batalkan'),
            ),
            kanan: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: proses ? null : onTolak,
              icon: const Icon(Icons.close),
              label: const Text('Tolak'),
            ),
          ),
        ],
        _ => const <Widget>[],
      };
    }

    if (peminjaman.status == StatusPeminjaman.dipinjam) {
      return <Widget>[
        Text(
          'Barang sedang Anda pinjam. Kembalikan melalui pengelola.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.textSecondary),
        ),
      ];
    }
    if (peminjaman.dapatDiubahJadwal) {
      return <Widget>[
        _duaAksi(
          kiri: OutlinedButton.icon(
            onPressed: proses ? null : onBatalkan,
            icon: const Icon(Icons.close),
            label: const Text('Batalkan'),
          ),
          kanan: FilledButton.icon(
            onPressed: proses ? null : onUbahJadwal,
            icon: const Icon(Icons.edit_calendar_outlined),
            label: const Text('Ubah Jadwal'),
          ),
        ),
      ];
    }
    if (peminjaman.dapatDibatalkan) {
      return <Widget>[
        OutlinedButton.icon(
          onPressed: proses ? null : onBatalkan,
          icon: const Icon(Icons.close),
          label: const Text('Batalkan Pengajuan'),
        ),
      ];
    }
    return <Widget>[
      FilledButton.icon(
        onPressed: proses ? null : onAjukanLagi,
        icon: const Icon(Icons.add_task_outlined),
        label: const Text('Ajukan Lagi'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> aksi = _isiAksi(context);
    if (aksi.isEmpty) {
      return const SizedBox.shrink();
    }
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (proses) ...<Widget>[
              const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: AppSpacing.sm),
            ],
            for (int i = 0; i < aksi.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              aksi[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _DialogAlasan extends StatefulWidget {
  const _DialogAlasan({
    required this.judul,
    required this.aksi,
    required this.petunjuk,
  });

  final String judul;
  final String aksi;
  final String petunjuk;

  @override
  State<_DialogAlasan> createState() => _DialogAlasanState();
}

class _DialogAlasanState extends State<_DialogAlasan> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _alasan = TextEditingController();

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  void _kirim() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(_alasan.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.judul),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.petunjuk,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _alasan,
              autofocus: true,
              maxLength: 255,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Alasan',
                hintText: 'Tuliskan alasan yang jelas...',
                alignLabelWithHint: true,
              ),
              validator: (String? nilai) {
                final String isi = (nilai ?? '').trim();
                if (isi.isEmpty) {
                  return 'Alasan wajib diisi.';
                }
                if (isi.length < 5) {
                  return 'Alasan minimal 5 karakter.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: _kirim,
          child: Text(widget.aksi),
        ),
      ],
    );
  }
}
