import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/app_failure.dart';
import '../../../data/providers.dart';
import '../../../domain/models/barang.dart';
import '../../../domain/models/session.dart';
import '../../../domain/models/sync_outcome.dart';
import '../../../routing/app_router.dart';
import '../../auth/view_models/session_controller.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/view_models/sync_controller.dart';
import '../../core/widgets/sync_status.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../../peminjaman/view_models/peminjaman_list_view_model.dart';
import '../view_models/beranda_view_model.dart';
import '../view_models/detail_barang_view_model.dart';
import '../widgets/barang_card.dart';

/// Beranda peminjam dan halaman kelola barang pengelola.
///
/// Pencarian dan filter kategori dijalankan pada cache Hive. Tarik untuk
/// menyegarkan mencoba sinkronisasi lebih dulu, lalu membaca ulang cache.
class BerandaScreen extends ConsumerStatefulWidget {
  const BerandaScreen({this.modeKelola = false, super.key});

  /// true = tampilan pengelola dengan aksi tambah/ubah/hapus.
  final bool modeKelola;

  @override
  ConsumerState<BerandaScreen> createState() => _BerandaScreenState();
}

class _BerandaScreenState extends ConsumerState<BerandaScreen> {
  final TextEditingController _pencarian = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _pencarian.dispose();
    super.dispose();
  }

  void _cari(String nilai) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) {
        return;
      }
      ref
          .read(berandaViewModelProvider.notifier)
          .terapkanFilter(keyword: nilai);
    });
  }

  Future<void> _pilihKategori(KategoriBarang? kategori) async {
    await ref
        .read(berandaViewModelProvider.notifier)
        .terapkanFilter(
          kategori: kategori,
          bersihkanKategori: kategori == null,
        );
  }

  Future<void> _segarkan() async {
    final SyncOutcome? hasil = await ref
        .read(syncProvider.notifier)
        .sinkronkan();
    if (!mounted) {
      return;
    }
    ref.invalidate(dashboardViewModelProvider);
    ref.invalidate(peminjamanListProvider);
    await ref.read(berandaViewModelProvider.notifier).muatUlang();
    if (!mounted) {
      return;
    }
    if (hasil != null && hasil.offline) {
      tampilkanHasilSinkron(context, hasil);
    }
  }

  Future<void> _menuBarang(Barang barang) async {
    final String? aksi = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Wrap(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                barang.nama,
                style: Theme.of(sheetContext).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Ubah barang'),
              onTap: () => Navigator.of(sheetContext).pop('ubah'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline,
                color: AppColors.danger,
              ),
              title: const Text(
                'Hapus barang',
                style: TextStyle(color: AppColors.danger),
              ),
              subtitle: const Text('Data lokal dihapus lalu disinkronkan'),
              onTap: () => Navigator.of(sheetContext).pop('hapus'),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (!mounted || aksi == null) {
      return;
    }
    if (aksi == 'ubah') {
      context.push(Rute.ubahBarangPath(barang.id));
      return;
    }
    await _hapusBarang(barang);
  }

  Future<void> _hapusBarang(Barang barang) async {
    final bool? setuju = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Hapus barang?'),
        content: Text(
          '${barang.nama} akan dihapus dari daftar. Riwayat peminjaman yang '
          'sudah ada tetap tersimpan.',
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
    if (setuju != true || !mounted) {
      return;
    }
    try {
      await ref.read(repositoryProvider).hapusBarang(barang.id);
      if (!mounted) {
        return;
      }
      ref.invalidate(berandaViewModelProvider);
      ref.invalidate(dashboardViewModelProvider);
      ref.invalidate(barangDetailProvider(barang.id));
      final SyncOutcome? hasil = await sinkronSetelahPerubahan(context, ref);
      if (!mounted) {
        return;
      }
      tampilkanHasilSinkron(context, hasil);
    } catch (error) {
      if (mounted) {
        tampilkanError(context, error);
      }
    }
  }

  void _tambahBarang() => context.push(Rute.barangBaru);

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Barang>> asyncDaftar = ref.watch(
      berandaViewModelProvider,
    );
    final Session? sesi = ref.watch(sessionProvider).value;
    final TextTheme teks = Theme.of(context).textTheme;
    final List<Barang> daftar = asyncDaftar.value ?? const <Barang>[];
    final bool memuat = asyncDaftar.isLoading && !asyncDaftar.hasValue;
    final KategoriBarang? kategoriAktif = ref
        .watch(berandaViewModelProvider.notifier)
        .kategori;

    return Scaffold(
      appBar: AppBar(
        title: AppBrandTitle(
          subtitle: widget.modeKelola
              ? 'Kelola inventaris'
              : 'Peminjaman barang organisasi',
        ),
        actions: <Widget>[
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.sm),
            child: Center(child: SyncStatusCard(ringkas: true)),
          ),
        ],
      ),
      floatingActionButton: widget.modeKelola
          ? FloatingActionButton.extended(
              onPressed: _tambahBarang,
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
              tooltip: 'Tambah barang baru',
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _segarkan,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate(<Widget>[
                  if (sesi != null)
                    _KartuSapaan(sesi: sesi, admin: widget.modeKelola),
                  if (sesi != null) const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _pencarian,
                    onChanged: (String nilai) {
                      setState(() {});
                      _cari(nilai);
                    },
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Cari nama, kategori, atau organisasi...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _pencarian.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus pencarian',
                              onPressed: () {
                                _pencarian.clear();
                                setState(() {});
                                _cari('');
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        ChoiceChip(
                          label: const Text('Semua'),
                          selected: kategoriAktif == null,
                          onSelected: (_) => _pilihKategori(null),
                        ),
                        for (final KategoriBarang kategori
                            in KategoriBarang.values) ...<Widget>[
                          const SizedBox(width: AppSpacing.sm),
                          ChoiceChip(
                            avatar: Icon(ikonKategori(kategori), size: 16),
                            label: Text(kategori.label),
                            selected: kategoriAktif == kategori,
                            onSelected: (bool dipilih) =>
                                _pilihKategori(dipilih ? kategori : null),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          widget.modeKelola
                              ? 'Daftar inventaris'
                              : 'Daftar barang',
                          style: teks.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (!memuat)
                        Text(
                          '${daftar.length} item',
                          style: teks.labelMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ]),
              ),
            ),
            if (memuat)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (asyncDaftar.hasError && !asyncDaftar.hasValue)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.error_outline,
                  judul: 'Gagal memuat data',
                  pesan: asyncDaftar.error is AppFailure
                      ? (asyncDaftar.error! as AppFailure).message
                      : 'Terjadi kesalahan saat membaca data lokal.',
                  aksi: FilledButton(
                    onPressed: () => ref
                        .read(berandaViewModelProvider.notifier)
                        .muatUlangDenganLoading(),
                    child: const Text('Coba lagi'),
                  ),
                ),
              )
            else if (daftar.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: _pencarian.text.trim().isEmpty
                      ? Icons.inventory_2_outlined
                      : Icons.search_off,
                  judul: _pencarian.text.trim().isEmpty
                      ? 'Belum ada barang'
                      : 'Barang tidak ditemukan',
                  pesan: _pencarian.text.trim().isEmpty
                      ? widget.modeKelola
                            ? 'Tambahkan barang atau ruangan pertama untuk '
                                  'organisasi.'
                            : 'Belum ada barang yang terdaftar. Tarik untuk '
                                  'menyegarkan.'
                      : 'Coba kata kunci lain atau pilih kategori berbeda.',
                  aksi: widget.modeKelola && _pencarian.text.trim().isEmpty
                      ? FilledButton.icon(
                          onPressed: _tambahBarang,
                          icon: const Icon(Icons.add),
                          label: const Text('Tambah barang'),
                        )
                      : null,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xxl * 2,
                ),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((
                    BuildContext context,
                    int index,
                  ) {
                    final Barang barang = daftar[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: BarangCard(
                        barang: barang,
                        onTap: () =>
                            context.push(Rute.detailBarangPath(barang.id)),
                        onMore: widget.modeKelola
                            ? () => _menuBarang(barang)
                            : null,
                      ),
                    );
                  }, childCount: daftar.length),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _KartuSapaan extends StatelessWidget {
  const _KartuSapaan({required this.sesi, required this.admin});

  final Session sesi;
  final bool admin;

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
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(
              admin ? Icons.inventory_2_outlined : Icons.waving_hand_outlined,
              color: AppColors.surface,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Halo, ${sesi.nama}',
                  style: teks.titleMedium?.copyWith(
                    color: AppColors.surface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  admin
                      ? 'Kelola data inventaris organisasi.'
                      : 'Temukan barang yang ingin dipinjam.',
                  style: teks.bodySmall?.copyWith(
                    color: AppColors.surface.withValues(alpha: 0.82),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            ),
            child: Text(
              sesi.peran.label,
              style: teks.labelSmall?.copyWith(
                color: AppColors.surface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
