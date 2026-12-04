import 'package:flutter/material.dart';

import '../themes/app_colors.dart';
import '../themes/app_spacing.dart';

/// Logo aplikasi dari `assets/images/logo_sipbar.png`.
///
/// Aset tersebut berisi lambang berlatarbelakang transparan. Tulisan
/// "SIPBAR CPL" sengaja tidak disertakan karena sudah ditampilkan sebagai
/// teks di samping logo. Ikon launcher dibuat dari lambang yang sama.
class AppLogo extends StatelessWidget {
  const AppLogo({this.size = 72, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo SIPBAR CPL',
      image: true,
      child: Image.asset(
        'assets/images/logo_sipbar.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
          return Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(size * 0.24),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.inventory_2_outlined,
              size: size * 0.5,
              color: AppColors.primary,
            ),
          );
        },
      ),
    );
  }
}

/// Judul aplikasi berlogo untuk AppBar.
class AppBrandTitle extends StatelessWidget {
  const AppBrandTitle({this.subtitle, super.key});

  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final TextTheme teks = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const AppLogo(size: 40),
        const SizedBox(width: AppSpacing.sm),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'SIPBAR CPL',
              style: teks.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: teks.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
