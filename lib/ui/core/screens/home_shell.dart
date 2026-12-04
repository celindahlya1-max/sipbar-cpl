import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/session.dart';
import '../../../domain/models/sync_outcome.dart';
import '../../../routing/app_router.dart';
import '../../auth/view_models/session_controller.dart';
import '../../barang/view_models/beranda_view_model.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../../peminjaman/view_models/peminjaman_list_view_model.dart';
import '../view_models/sync_controller.dart';

/// Kerangka navigasi bawah yang menyesuaikan peran pengguna.
///
/// Peminjam mendapat Beranda, Peminjaman Saya, dan Profil. Pengelola mendapat
/// Dashboard, Kelola Barang, Verifikasi, dan Profil. Sinkronisasi awal dicoba
/// sekali saat shell dibuka, tanpa menghalangi tampilan lokal.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sinkronAwal();
    });
  }

  Future<void> _sinkronAwal() async {
    if (!mounted) {
      return;
    }
    final SyncOutcome? hasil = await ref
        .read(syncProvider.notifier)
        .sinkronkan();
    if (!mounted || hasil == null) {
      return;
    }
    if (hasil.totalDitarik > 0 || hasil.totalTerkirim > 0 || hasil.adaKonflik) {
      ref.invalidate(berandaViewModelProvider);
      ref.invalidate(dashboardViewModelProvider);
      ref.invalidate(peminjamanListProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Session? sesi = ref.watch(sessionProvider).value;
    final bool pengelola = sesi?.peran.adalahPengelola ?? false;
    final String lokasi = GoRouterState.of(context).uri.path;

    final List<_TujuanNav> tujuan = pengelola
        ? const <_TujuanNav>[
            _TujuanNav(
              path: Rute.dashboard,
              label: 'Dashboard',
              ikon: Icons.dashboard_outlined,
              ikonAktif: Icons.dashboard,
            ),
            _TujuanNav(
              path: Rute.kelolaBarang,
              label: 'Kelola',
              ikon: Icons.inventory_2_outlined,
              ikonAktif: Icons.inventory_2,
            ),
            _TujuanNav(
              path: Rute.kelolaPeminjaman,
              label: 'Verifikasi',
              ikon: Icons.fact_check_outlined,
              ikonAktif: Icons.fact_check,
            ),
            _TujuanNav(
              path: Rute.profil,
              label: 'Profil',
              ikon: Icons.person_outline,
              ikonAktif: Icons.person,
            ),
          ]
        : const <_TujuanNav>[
            _TujuanNav(
              path: Rute.beranda,
              label: 'Beranda',
              ikon: Icons.storefront_outlined,
              ikonAktif: Icons.storefront,
            ),
            _TujuanNav(
              path: Rute.peminjaman,
              label: 'Peminjaman',
              ikon: Icons.assignment_outlined,
              ikonAktif: Icons.assignment,
            ),
            _TujuanNav(
              path: Rute.profil,
              label: 'Profil',
              ikon: Icons.person_outline,
              ikonAktif: Icons.person,
            ),
          ];

    int terpilih = 0;
    for (int i = 0; i < tujuan.length; i++) {
      if (lokasi == tujuan[i].path ||
          (tujuan[i].path == Rute.kelolaBarang &&
              lokasi.startsWith('${Rute.kelolaBarang}/'))) {
        terpilih = i;
        break;
      }
    }

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: terpilih,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (int index) {
          if (index != terpilih) {
            context.go(tujuan[index].path);
          }
        },
        destinations: <Widget>[
          for (final _TujuanNav item in tujuan)
            NavigationDestination(
              icon: Icon(item.ikon),
              selectedIcon: Icon(item.ikonAktif),
              label: item.label,
              tooltip: item.label,
            ),
        ],
      ),
    );
  }
}

class _TujuanNav {
  const _TujuanNav({
    required this.path,
    required this.label,
    required this.ikon,
    required this.ikonAktif,
  });

  final String path;
  final String label;
  final IconData ikon;
  final IconData ikonAktif;
}
