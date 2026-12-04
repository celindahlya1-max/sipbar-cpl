import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/app_failure.dart';
import '../../../domain/models/peminjaman.dart';
import '../../../domain/models/session.dart';
import '../../../domain/models/sync_outcome.dart';
import '../../../routing/app_router.dart';
import '../../auth/view_models/session_controller.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/view_models/sync_controller.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/sync_status.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../view_models/peminjaman_list_view_model.dart';
import '../widgets/peminjaman_card.dart';

/// Daftar peminjaman milik peminjam atau seluruh pengajuan untuk pengelola.
class PeminjamanListScreen extends ConsumerWidget {
  const PeminjamanListScreen({this.modeKelola = false, super.key});

  final bool modeKelola;

  Future<void> _segarkan(WidgetRef ref) async {
    await ref.read(syncProvider.notifier).sinkronkan();
    ref.invalidate(dashboardViewModelProvider);
    await ref.read(peminjamanListProvider.notifier).muatUlang();
  }

  Future<void> _sinkronDanTampilkan(BuildContext context, WidgetRef ref) async {
    final SyncOutcome? hasil = await ref
        .read(syncProvider.notifier)
        .sinkronkan();
    if (!context.mounted) {
      return;
    }
    ref.invalidate(dashboardViewModelProvider);
    await ref.read(peminjamanListProvider.notifier).muatUlang();
    if (!context.mounted) {
      return;
    }
    tampilkanHasilSinkron(context, hasil);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Peminjaman>> asyncDaftar = ref.watch(
      peminjamanListProvider,
    );
    final Session? sesi = ref.watch(sessionProvider).value;
    final bool pengelola = sesi?.peran.adalahPengelola ?? false;
    final FilterPeminjaman filter = ref
        .watch(peminjamanListProvider.notifier)
        .filter;
    final List<Peminjaman> daftar = asyncDaftar.value ?? const <Peminjaman>[];
    final bool memuat = asyncDaftar.isLoading && !asyncDaftar.hasValue;
    final int perluTindakan = daftar
        .where((Peminjaman item) => item.perluTindakan)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Text(modeKelola ? 'Verifikasi Peminjaman' : 'Peminjaman Saya'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Sinkronkan peminjaman',
            onPressed: () => _sinkronDanTampilkan(context, ref),
            icon: const Icon(Icons.sync),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: RefreshIndicator(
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
            if (pengelola && perluTindakan > 0) ...<Widget>[
              _BannerTindakan(jumlah: perluTindakan),
              const SizedBox(height: AppSpacing.md),
            ],
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final FilterPeminjaman item in FilterPeminjaman.values)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: ChoiceChip(
                        label: Text(item.label),
                        selected: filter == item,
                        onSelected: (_) => ref
                            .read(peminjamanListProvider.notifier)
                            .terapkanFilter(item),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    modeKelola ? 'Pengajuan masuk' : 'Riwayat pengajuan',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (!memuat)
                  Text(
                    '${daftar.length} pengajuan',
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (memuat)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (asyncDaftar.hasError && !asyncDaftar.hasValue)
              EmptyState(
                icon: Icons.error_outline,
                judul: 'Gagal memuat peminjaman',
                pesan: asyncDaftar.error is AppFailure
                    ? (asyncDaftar.error! as AppFailure).message
                    : 'Data peminjaman tidak dapat dibaca dari perangkat.',
                aksi: FilledButton(
                  onPressed: () =>
                      ref.read(peminjamanListProvider.notifier).muatUlang(),
                  child: const Text('Coba lagi'),
                ),
              )
            else if (daftar.isEmpty)
              EmptyState(
                icon: Icons.assignment_outlined,
                judul: modeKelola
                    ? 'Tidak ada pengajuan'
                    : 'Belum ada peminjaman',
                pesan: filter == FilterPeminjaman.semua
                    ? modeKelola
                          ? 'Pengajuan baru dari peminjam akan muncul di sini.'
                          : 'Ajukan peminjaman dari halaman detail barang.'
                    : 'Tidak ada pengajuan dengan status ${filter.label}. '
                          'Pilih filter lain.',
                aksi: filter == FilterPeminjaman.semua && !modeKelola
                    ? FilledButton.icon(
                        onPressed: () => context.go(Rute.beranda),
                        icon: const Icon(Icons.search),
                        label: const Text('Cari barang'),
                      )
                    : null,
              )
            else
              for (final Peminjaman item in daftar)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: PeminjamanCard(
                    peminjaman: item,
                    tampilkanPemohon: pengelola,
                    onTap: () =>
                        context.push(Rute.peminjamanDetailPath(item.id)),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _BannerTindakan extends StatelessWidget {
  const _BannerTindakan({required this.jumlah});

  final int jumlah;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.pending_actions_outlined, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              '$jumlah pengajuan menunggu keputusan Anda.',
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
