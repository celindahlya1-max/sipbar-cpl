import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sipbar_cpl/core/utils/date_helper.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('DateHelper.toIsoDate', () {
    test('memakai nol di depan untuk bulan dan tanggal satu digit', () {
      expect(DateHelper.toIsoDate(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('membuang bagian jam', () {
      expect(
        DateHelper.toIsoDate(DateTime(2026, 10, 29, 23, 59, 59)),
        '2026-10-29',
      );
    });
  });

  group('DateHelper.parseIsoDate', () {
    test('membalikkan toIsoDate', () {
      final DateTime tanggal = DateTime(2026, 12, 31, 14, 30);
      final DateTime hasil = DateHelper.parseIsoDate(
        DateHelper.toIsoDate(tanggal),
      );
      expect(hasil, DateTime(2026, 12, 31));
    });

    test('tryParseIsoDate mengembalikan null untuk teks tidak valid', () {
      expect(DateHelper.tryParseIsoDate(null), isNull);
      expect(DateHelper.tryParseIsoDate(''), isNull);
      expect(DateHelper.tryParseIsoDate('31-12-2026'), isNull);
      expect(DateHelper.tryParseIsoDate('2026-10-5'), isNull);
      expect(DateHelper.tryParseIsoDate('2026-13-01'), isNull);
      expect(DateHelper.tryParseIsoDate('2026-02-30'), isNull);
      expect(DateHelper.tryParseIsoDate('2026-10-05T08:00:00'), isNull);
    });

    test('parseIsoDate melempar FormatException untuk tanggal tidak valid', () {
      expect(
        () => DateHelper.parseIsoDate('31-12-2026'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => DateHelper.parseIsoDate('2026-02-30'),
        throwsA(isA<FormatException>()),
      );
    });
  });

  test(
    'urutan teks ISO sama dengan urutan tanggal (validasi bentrok jadwal)',
    () {
      final String awal = DateHelper.toIsoDate(DateTime(2026, 10, 5));
      final String akhir = DateHelper.toIsoDate(DateTime(2026, 10, 12));
      final String diAntara = DateHelper.toIsoDate(DateTime(2026, 10, 8));

      expect(awal.compareTo(akhir) < 0, isTrue);
      expect(
        diAntara.compareTo(awal) > 0 && diAntara.compareTo(akhir) < 0,
        isTrue,
      );
    },
  );

  test('formatTanggal memakai nama bulan Bahasa Indonesia', () {
    expect(DateHelper.formatTanggal(DateTime(2026, 10, 5)), '05 Okt 2026');
  });
}
