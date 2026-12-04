import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'repositories/sipbar_repository.dart';
import 'repositories/sipbar_repository_hybrid_impl.dart';
import 'services/api_service.dart';
import 'services/hive_service.dart';

/// Instance Hive yang sudah dibuka di `main.dart`.
///
/// Provider ini sengaja tidak membuat instance sendiri karena pembukaan box
/// bersifat async dan harus selesai sebelum UI pertama dirender.
final Provider<HiveService> hiveServiceProvider = Provider<HiveService>(
  (Ref ref) => throw StateError(
    'HiveService belum di-override. Panggil Hive.initFlutter() dan '
    'HiveService.init() di main.dart.',
  ),
);

/// Satu client REST untuk seluruh aplikasi.
final Provider<ApiService> apiServiceProvider = Provider<ApiService>((Ref ref) {
  final ApiService layanan = ApiService();
  ref.onDispose(layanan.close);
  return layanan;
});

/// Titik akses data tunggal untuk seluruh ViewModel.
///
/// Repository membaca Hive dan memakai [apiServiceProvider] hanya saat
/// sinkronisasi dipicu, sehingga layar tetap tampil meski server mati.
final Provider<SipbarRepository> repositoryProvider =
    Provider<SipbarRepository>((Ref ref) {
      return SipbarRepositoryHybridImpl(
        hive: ref.watch(hiveServiceProvider),
        api: ref.watch(apiServiceProvider),
      );
    });
