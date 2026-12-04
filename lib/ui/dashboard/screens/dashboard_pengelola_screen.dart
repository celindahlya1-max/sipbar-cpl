import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/app_failure.dart';
import '../../../domain/models/peminjaman.dart';
import '../../../domain/models/session.dart';
import '../../../domain/models/statistik_inventaris.dart';
import '../../../domain/models/sync_outcome.dart';
import '../../../routing/app_router.dart';
import '../../auth/view_models/session_controller.dart';
import '../../barang/view_models/beranda_view_model.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/view_models/sync_controller.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/info_row.dart';
import '../../core/widgets/sync_status.dart';
import '../../peminjaman/view_models/peminjaman_list_view_model.dart';
import '../../peminjaman/widgets/peminjaman_card.dart';
import '../view_models/dashboard_view_model.dart';

/// Dashboard pengelola: statistik inventaris, pintasan, dan antrean verifikasi.
class DashboardPengelolaScreen extends ConsumerWidget {
  const DashboardPengelolaScreen({super.key});

  Future<void> _segarkan(BuildContext context, WidgetRef ref) async {
    final SyncOutcome? hasil = await ref
        .read(syncProvider.notifier)
        .sinkronkan();
    if (!context.mounted) {
      return;
    }
    ref.invalidate(peminjamanListProvider);
    ref.invalidate(berandaViewModelProvider);
    await ref.read(dashboardViewModelProvider.notifier).muatUlang();
    if (!context.mounted) {
      return;
    }
    if (hasil != null && hasil.offline) {
      tampilkanHasilSinkron(context, hasil);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DashboardData> asyncData = ref.watch(
      dashboardViewModelProvider,
    );
    final Session? sesi = ref.watch(sessionProvider).value;
    final DashboardData? data = asyncData.value;
    final bool memuat = asyncData.isLoading && !asyncData.hasValue;
    final TextTheme teks = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Pengelola'),
        actions: <Widget>[
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.sm),
            child: Center(child: SyncStatusCard(ringkas: true)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _segarkan(context, ref),
        child: memuat
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : asyncData.hasError && !asyncData.hasValue
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: <Widget>[
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.7,
                    child: EmptyState(
                      icon: Icons.error_outline,
                      judul: 'Gagal memuat dashboard',
                      pesan: asyncData.error is AppFailure
                          ? (asyncData.error! as AppFailure).message
                          : 'Data inventaris tidak dapat dibaca.',
                      aksi: FilledButton(
                        onPressed: () => ref
                            .read(dashboardViewModelProvider.notifier)
                            .muatUlang(),
                        child: const Text('Coba lagi'),
                      ),
                    ),
                  ),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                children: <Widget>[
                  _Sapaan(sesi: sesi),
                  const SizedBox(height: AppSpacing.lg),
                  if (data != null) ...<Widget>[
                    if (data.statistik.terlambat > 0) ...<Widget>[
                      _PeringatanTerlambat(jumlah: data.statistik.terlambat),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    const SectionHeader(judul: 'Ringkasan inventaris'),
                    const SizedBox(height: AppSpacing.sm),
                    _GridStatistik(statistik: data.statistik),
                    const SizedBox(height: AppSpacing.lg),
                    const SectionHeader(judul: 'Pintasan'),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _Pintasan(
                            ikon: Icons.inventory_2_outlined,
                            judul: 'Kelola Barang',
                            keterangan: '${data.statistik.totalBarang} item',
                            warna: AppColors.primary,
                            onTap: () => context.go(Rute.kelolaBarang),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _Pintasan(
                            ikon: Icons.fact_check_outlined,
                            judul: 'Verifikasi',
                            keterangan: '${data.statistik.menunggu} menunggu',
                            warna: AppColors.warning,
                            onTap: () => context.go(Rute.kelolaPeminjaman),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SectionHeader(
                      judul: 'Perlu diverifikasi',
                      aksi: TextButton(
                        onPressed: () => context.go(Rute.kelolaPeminjaman),
                        child: const Text('Lihat semua'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (data.antrean.isEmpty)
                      const _AntreanKosong()
                    else
                      for (final Peminjaman item in data.antrean)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: PeminjamanCard(
                            peminjaman: item,
                            tampilkanPemohon: true,
                            onTap: () => context.push(
                              Rute.peminjamanDetailPath(item.id),
                            ),
                          ),
                        ),
                  ] else
                    Text(
                      'Data dashboard belum tersedia.',
                      style: teks.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _Sapaan extends StatelessWidget {
  const _Sapaan({required this.sesi});

  final Session? sesi;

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
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.2),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.admin_panel_settings_outlined,
              color: AppColors.surface,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  sesi == null ? 'Pengelola Inventaris' : 'Halo, ${sesi!.nama}',
                  style: teks.titleMedium?.copyWith(
                    color: AppColors.surface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sesi == null
                      ? 'Sesi belum termuat.'
                      : '${sesi!.nim} • ${sesi!.peran.label}',
                  style: teks.bodySmall?.copyWith(
                    color: AppColors.surface.withValues(alpha: 0.82),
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

class _PeringatanTerlambat extends StatelessWidget {
  const _PeringatanTerlambat({required this.jumlah});

  final int jumlah;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.warning_amber_outlined, color: AppColors.danger),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '$jumlah peminjaman melewati tanggal kembali. Segera tindak '
              'lanjuti pengembaliannya.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridStatistik extends StatelessWidget {
  const _GridStatistik({required this.statistik});

  final StatistikInventaris statistik;

  @override
  Widget build(BuildContext context) {
    final List<Widget> kartu = <Widget>[
      _KartuStat(
        label: 'Total Barang',
        nilai: statistik.totalBarang,
        ikon: Icons.inventory_2_outlined,
        warna: AppColors.primary,
      ),
      _KartuStat(
        label: 'Tersedia',
        nilai: statistik.tersedia,
        ikon: Icons.check_circle_outline,
        warna: AppColors.success,
      ),
      _KartuStat(
        label: 'Dipinjam',
        nilai: statistik.dipinjam,
        ikon: Icons.inventory_outlined,
        warna: AppColors.cyan,
      ),
      _KartuStat(
        label: 'Menunggu',
        nilai: statistik.menunggu,
        ikon: Icons.pending_actions_outlined,
        warna: AppColors.warning,
      ),
      _KartuStat(
        label: 'Disetujui',
        nilai: statistik.disetujui,
        ikon: Icons.task_alt,
        warna: AppColors.primary,
      ),
      _KartuStat(
        label: 'Terlambat',
        nilai: statistik.terlambat,
        ikon: Icons.warning_amber_outlined,
        warna: AppColors.danger,
      ),
    ];
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: AppSpacing.md,
      crossAxisSpacing: AppSpacing.md,
      childAspectRatio: 1.55,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: kartu,
    );
  }
}

class _KartuStat extends StatelessWidget {
  const _KartuStat({
    required this.label,
    required this.nilai,
    required this.ikon,
    required this.warna,
  });

  final String label;
  final int nilai;
  final IconData ikon;
  final Color warna;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: warna.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
              ),
              child: Icon(ikon, size: 20, color: warna),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '$nilai',
                    style: teks.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: teks.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pintasan extends StatelessWidget {
  const _Pintasan({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.warna,
    required this.onTap,
  });

  final IconData ikon;
  final String judul;
  final String keterangan;
  final Color warna;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return SizedBox(
      height: 112,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: warna.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusButton,
                        ),
                      ),
                      child: Icon(ikon, size: 18, color: warna),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.arrow_forward,
                      size: 16,
                      color: AppColors.muted,
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  judul,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: teks.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  keterangan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: teks.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AntreanKosong extends StatelessWidget {
  const _AntreanKosong();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.task_alt, color: AppColors.success),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Tidak ada pengajuan yang menunggu verifikasi.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
