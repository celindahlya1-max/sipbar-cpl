import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_helper.dart';
import '../../../domain/models/session.dart';
import '../../auth/view_models/session_controller.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/info_row.dart';
import '../../core/widgets/sync_status.dart';

/// Profil pengguna, status sinkronisasi, dan tombol keluar.
class ProfilScreen extends ConsumerWidget {
  const ProfilScreen({super.key});

  Future<void> _keluar(BuildContext context, WidgetRef ref) async {
    final bool? setuju = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Keluar aplikasi?'),
        content: const Text(
          'Data lokal tetap tersimpan. Anda perlu masuk kembali untuk '
          'melanjutkan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (setuju ?? false) {
      await ref.read(sessionProvider.notifier).keluar();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Session?> asyncSesi = ref.watch(sessionProvider);
    final Session? sesi = asyncSesi.value;
    final TextTheme teks = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Keluar',
            onPressed: sesi == null ? null : () => _keluar(context, ref),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: asyncSesi.isLoading && !asyncSesi.hasValue
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : sesi == null
          ? const EmptyState(
              icon: Icons.person_off_outlined,
              judul: 'Sesi tidak ditemukan',
              pesan: 'Silakan masuk kembali untuk melihat profil.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                _KartuProfil(sesi: sesi),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(judul: 'Akun'),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      children: <Widget>[
                        InfoRow(
                          ikon: Icons.badge_outlined,
                          label: 'NIM',
                          nilai: sesi.nim,
                        ),
                        InfoRow(
                          ikon: Icons.groups_outlined,
                          label: 'Organisasi',
                          nilai: sesi.organisasi,
                        ),
                        InfoRow(
                          ikon: Icons.verified_user_outlined,
                          label: 'Peran',
                          nilai: sesi.peran.label,
                          warnaNilai: AppColors.primary,
                        ),
                        InfoRow(
                          ikon: Icons.login_outlined,
                          label: 'Masuk sejak',
                          nilai: DateHelper.formatWaktu(sesi.loginAt),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(judul: 'Sinkronisasi'),
                const SizedBox(height: AppSpacing.sm),
                const SyncStatusCard(),
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(judul: 'Tentang aplikasi'),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const AppLogo(size: 44),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'SIPBAR CPL',
                                    style: teks.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Versi 1.0.0',
                                    style: teks.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Sistem Peminjaman Barang Organisasi. Data '
                          'disimpan di perangkat dan disinkronkan dengan '
                          'server kampus saat koneksi tersedia.',
                          style: teks.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                OutlinedButton.icon(
                  onPressed: () => _keluar(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    minimumSize: const Size.fromHeight(AppSpacing.minTouch),
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Keluar dari akun'),
                ),
              ],
            ),
    );
  }
}

class _KartuProfil extends StatelessWidget {
  const _KartuProfil({required this.sesi});

  final Session sesi;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    final String inisial = sesi.nama.trim().isEmpty
        ? '?'
        : sesi.nama
              .trim()
              .split(RegExp(r'\s+'))
              .take(2)
              .map((String kata) => kata.characters.first.toUpperCase())
              .join();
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
      child: Row(
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.18),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.surface.withValues(alpha: 0.5),
                width: 2,
              ),
            ),
            child: Text(
              inisial,
              style: teks.headlineSmall?.copyWith(
                color: AppColors.surface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  sesi.nama,
                  style: teks.titleLarge?.copyWith(
                    color: AppColors.surface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${sesi.nim} • ${sesi.organisasi}',
                  style: teks.bodySmall?.copyWith(
                    color: AppColors.surface.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.2),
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
          ),
        ],
      ),
    );
  }
}
