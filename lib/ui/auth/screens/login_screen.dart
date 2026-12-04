import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/app_failure.dart';
import '../../core/themes/app_colors.dart';
import '../../core/themes/app_spacing.dart';
import '../../core/widgets/app_logo.dart';
import '../view_models/login_view_model.dart';

/// Layar masuk.
///
/// Mode awal proyek memakai autentikasi lokal (box `users` di Hive) supaya
/// aplikasi dapat didemokan tanpa server autentikasi.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  /// State lokal form (bukan data bersama), jadi cukup memakai setState.
  bool _sandiTersembunyi = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _isiAkun(String nim) {
    _identifierController.text = nim;
    _passwordController.text = 'sipbar123';
    _formKey.currentState?.validate();
  }

  Future<void> _kirim() async {
    final bool valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      return;
    }
    FocusScope.of(context).unfocus();

    final bool berhasil = await ref
        .read(loginViewModelProvider.notifier)
        .masuk(
          identifier: _identifierController.text,
          password: _passwordController.text,
        );
    if (!mounted || berhasil) {
      // Navigasi setelah login ditangani router berdasarkan perubahan sesi.
      return;
    }

    final Object? error = ref.read(loginViewModelProvider).error;
    final String pesan = error is AppFailure
        ? error.message
        : 'Gagal masuk. Silakan coba lagi.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan), backgroundColor: AppColors.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool sedangMemuat = ref.watch(loginViewModelProvider).isLoading;
    final TextTheme teks = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.center,
                      child: const AppLogo(size: 112),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Masuk SIPBAR CPL',
                      textAlign: TextAlign.center,
                      style: teks.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Sistem Peminjaman Barang Organisasi',
                      textAlign: TextAlign.center,
                      style: teks.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    TextFormField(
                      controller: _identifierController,
                      textInputAction: TextInputAction.next,
                      autofillHints: const <String>[AutofillHints.username],
                      decoration: const InputDecoration(
                        labelText: 'NIM atau Email',
                        hintText: '23100001',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (String? nilai) {
                        final String isi = (nilai ?? '').trim();
                        if (isi.isEmpty) {
                          return 'NIM atau email wajib diisi.';
                        }
                        if (isi.length < 5) {
                          return 'NIM atau email terlalu pendek.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _sandiTersembunyi,
                      textInputAction: TextInputAction.done,
                      autofillHints: const <String>[AutofillHints.password],
                      onFieldSubmitted: (_) {
                        if (!sedangMemuat) {
                          _kirim();
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Kata Sandi',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _sandiTersembunyi
                              ? 'Tampilkan kata sandi'
                              : 'Sembunyikan kata sandi',
                          icon: Icon(
                            _sandiTersembunyi
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () {
                            setState(() {
                              _sandiTersembunyi = !_sandiTersembunyi;
                            });
                          },
                        ),
                      ),
                      validator: (String? nilai) {
                        final String isi = nilai ?? '';
                        if (isi.isEmpty) {
                          return 'Kata sandi wajib diisi.';
                        }
                        if (isi.length < 6) {
                          return 'Kata sandi minimal 6 karakter.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Semantics(
                      label: 'Tombol masuk',
                      child: FilledButton(
                        onPressed: sedangMemuat ? null : _kirim,
                        child: sedangMemuat
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.surface,
                                ),
                              )
                            : const Text('Masuk'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    _KartuInfo(
                      judul: 'Akun demo',
                      isi: const <String>[
                        'Peminjam — 23100001 / sipbar123',
                        'Pengelola — 23100002 / sipbar123',
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: sedangMemuat
                                ? null
                                : () => _isiAkun('23100001'),
                            icon: const Icon(Icons.person_outline, size: 18),
                            label: const Text('Akun peminjam'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: sedangMemuat
                                ? null
                                : () => _isiAkun('23100002'),
                            icon: const Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 18,
                            ),
                            label: const Text('Akun pengelola'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _KartuInfo(
                      judul: 'Offline-first',
                      isi: <String>[
                        'Data disimpan di perangkat (Hive) sehingga aplikasi '
                            'tetap bisa dipakai tanpa internet. Perubahan '
                            'dikirim otomatis saat server terhubung.',
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kotak informasi kecil di bawah tombol masuk.
class _KartuInfo extends StatelessWidget {
  const _KartuInfo({required this.judul, required this.isi});

  final String judul;
  final List<String> isi;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cyan.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.cyan.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            judul,
            style: teks.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final String baris in isi)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(
                baris,
                style: teks.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}
