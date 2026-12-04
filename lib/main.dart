import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app_sipbar.dart';
import 'data/providers.dart';
import 'data/services/hive_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Data locale untuk DateFormat('id_ID') di DateHelper.
  await initializeDateFormatting('id_ID');

  // Hive adalah cache lokal utama; box harus terbuka sebelum UI dirender.
  await Hive.initFlutter();
  final HiveService hive = HiveService();
  await hive.init();

  runApp(
    ProviderScope(
      overrides: [hiveServiceProvider.overrideWithValue(hive)],
      child: const SipbarApp(),
    ),
  );
}
