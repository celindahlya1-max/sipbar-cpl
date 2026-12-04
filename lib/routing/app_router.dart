import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/models/session.dart';
import '../ui/auth/screens/login_screen.dart';
import '../ui/auth/view_models/session_controller.dart';
import '../ui/barang/screens/barang_form_screen.dart';
import '../ui/barang/screens/beranda_screen.dart';
import '../ui/barang/screens/detail_barang_screen.dart';
import '../ui/core/screens/home_shell.dart';
import '../ui/core/screens/splash_screen.dart';
import '../ui/core/themes/app_colors.dart';
import '../ui/core/themes/app_spacing.dart';
import '../ui/dashboard/screens/dashboard_pengelola_screen.dart';
import '../ui/peminjaman/screens/detail_peminjaman_screen.dart';
import '../ui/peminjaman/screens/peminjaman_form_screen.dart';
import '../ui/peminjaman/screens/peminjaman_list_screen.dart';
import '../ui/profil/screens/profil_screen.dart';

/// Path dan nama route terpusat.
class Rute {
  const Rute._();

  static const String splash = '/';
  static const String login = '/login';
  static const String beranda = '/beranda';
  static const String dashboard = '/dashboard';
  static const String profil = '/profil';
  static const String peminjaman = '/peminjaman';
  static const String kelolaBarang = '/kelola/barang';
  static const String kelolaPeminjaman = '/kelola/peminjaman';
  static const String barangBaru = '/kelola/barang/baru';

  static const String namaSplash = 'splash';
  static const String namaLogin = 'login';
  static const String namaBeranda = 'beranda';
  static const String namaDashboard = 'dashboard';
  static const String namaProfil = 'profil';

  static String detailBarangPath(String id) => '/barang/$id';

  static String ubahBarangPath(String id) => '/kelola/barang/$id/ubah';

  static String ajukanPeminjamanPath(String barangId) =>
      '/peminjaman/baru/$barangId';

  static String peminjamanDetailPath(String id) => '/peminjaman/$id';

  static String ubahPeminjamanPath(String id) => '/peminjaman/$id/ubah';
}

/// Router tunggal aplikasi dengan guard peran terpusat.
///
/// - Belum login: selalu ke `/login`.
/// - Peminjam: beranda, peminjaman sendiri, profil.
/// - Pengelola: dashboard, kelola barang, verifikasi, profil.
/// - Detail/forms memakai route root agar navigasi bawah tidak menutupi form.
final Provider<GoRouter> routerProvider = Provider<GoRouter>((Ref ref) {
  final ValueNotifier<AsyncValue<Session?>> sesiNotifier =
      ValueNotifier<AsyncValue<Session?>>(ref.read(sessionProvider));

  ref.listen<AsyncValue<Session?>>(sessionProvider, (
    AsyncValue<Session?>? sebelumnya,
    AsyncValue<Session?> berikutnya,
  ) {
    sesiNotifier.value = berikutnya;
  });

  final GoRouter router = GoRouter(
    initialLocation: Rute.splash,
    refreshListenable: sesiNotifier,
    redirect: (BuildContext context, GoRouterState state) {
      final AsyncValue<Session?> status = sesiNotifier.value;
      final String lokasi = state.matchedLocation;
      final bool diSplash = lokasi == Rute.splash;
      final bool diLogin = lokasi == Rute.login;

      if (status.isLoading && !status.hasValue) {
        return diSplash ? null : Rute.splash;
      }

      final Session? sesi = status.value;
      if (sesi == null) {
        return diLogin ? null : Rute.login;
      }

      if (diLogin || diSplash) {
        return sesi.peran.adalahPengelola ? Rute.dashboard : Rute.beranda;
      }

      if (sesi.peran.adalahPengelola) {
        if (lokasi == Rute.beranda) {
          return Rute.dashboard;
        }
        if (lokasi == Rute.peminjaman ||
            lokasi.startsWith('${Rute.peminjaman}/baru/')) {
          return Rute.kelolaPeminjaman;
        }
        return null;
      }

      if (lokasi == Rute.dashboard ||
          lokasi == Rute.kelolaBarang ||
          lokasi == Rute.kelolaPeminjaman ||
          lokasi == Rute.barangBaru ||
          lokasi.startsWith('${Rute.kelolaBarang}/')) {
        return Rute.beranda;
      }

      return null;
    },
    errorBuilder: (BuildContext context, GoRouterState state) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.explore_off_outlined,
                    size: 56,
                    color: AppColors.muted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Halaman tidak ditemukan',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    state.uri.path,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: () => context.go(Rute.splash),
                    child: const Text('Kembali ke awal'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
    routes: <RouteBase>[
      GoRoute(
        path: Rute.splash,
        name: Rute.namaSplash,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        path: Rute.login,
        name: Rute.namaLogin,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) =>
            HomeShell(child: child),
        routes: <RouteBase>[
          GoRoute(
            path: Rute.beranda,
            name: Rute.namaBeranda,
            builder: (BuildContext context, GoRouterState state) =>
                const BerandaScreen(),
          ),
          GoRoute(
            path: Rute.dashboard,
            name: Rute.namaDashboard,
            builder: (BuildContext context, GoRouterState state) =>
                const DashboardPengelolaScreen(),
          ),
          GoRoute(
            path: Rute.kelolaBarang,
            builder: (BuildContext context, GoRouterState state) =>
                const BerandaScreen(modeKelola: true),
          ),
          GoRoute(
            path: Rute.kelolaPeminjaman,
            builder: (BuildContext context, GoRouterState state) =>
                const PeminjamanListScreen(modeKelola: true),
          ),
          GoRoute(
            path: Rute.peminjaman,
            builder: (BuildContext context, GoRouterState state) =>
                const PeminjamanListScreen(),
          ),
          GoRoute(
            path: Rute.profil,
            name: Rute.namaProfil,
            builder: (BuildContext context, GoRouterState state) =>
                const ProfilScreen(),
          ),
        ],
      ),
      GoRoute(
        path: Rute.barangBaru,
        builder: (BuildContext context, GoRouterState state) =>
            const BarangFormScreen(),
      ),
      GoRoute(
        path: '/barang/:id',
        builder: (BuildContext context, GoRouterState state) =>
            DetailBarangScreen(barangId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/kelola/barang/:id/ubah',
        builder: (BuildContext context, GoRouterState state) =>
            BarangFormScreen(barangId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/peminjaman/baru/:barangId',
        builder: (BuildContext context, GoRouterState state) =>
            PeminjamanFormScreen(barangId: state.pathParameters['barangId']!),
      ),
      GoRoute(
        path: '/peminjaman/:id/ubah',
        builder: (BuildContext context, GoRouterState state) =>
            PeminjamanFormScreen(peminjamanId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/peminjaman/:id',
        builder: (BuildContext context, GoRouterState state) =>
            DetailPeminjamanScreen(peminjamanId: state.pathParameters['id']!),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    sesiNotifier.dispose();
  });

  return router;
});
