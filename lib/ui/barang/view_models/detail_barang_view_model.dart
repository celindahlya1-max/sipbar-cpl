import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/barang.dart';
import '../../../domain/models/peminjaman.dart';

/// Barang tunggal untuk halaman detail/form.
final barangDetailProvider = FutureProvider.autoDispose.family<Barang?, String>(
  (Ref ref, String id) {
    return ref.watch(repositoryProvider).getBarangById(id);
  },
);

/// Seluruh jadwal peminjaman untuk satu barang, terbaru lebih dulu.
final jadwalBarangProvider = FutureProvider.autoDispose
    .family<List<Peminjaman>, String>((Ref ref, String id) {
      return ref.watch(repositoryProvider).getDaftarPeminjaman(barangId: id);
    });
