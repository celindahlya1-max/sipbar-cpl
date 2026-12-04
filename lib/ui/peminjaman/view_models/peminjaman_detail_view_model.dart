import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/peminjaman.dart';

/// Peminjaman tunggal untuk halaman detail dan form ubah jadwal.
final peminjamanDetailProvider = FutureProvider.autoDispose
    .family<Peminjaman?, String>((Ref ref, String id) {
      return ref.watch(repositoryProvider).getPeminjamanById(id);
    });
