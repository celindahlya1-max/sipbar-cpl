import 'package:flutter_test/flutter_test.dart';
import 'package:sipbar_cpl/core/utils/password_hasher.dart';

void main() {
  group('PasswordHasher', () {
    test('hash deterministik untuk salt & sandi yang sama', () {
      final String a = PasswordHasher.hash('sipbar123', salt: '23100001');
      final String b = PasswordHasher.hash('sipbar123', salt: '23100001');
      expect(a, b);
      expect(a.length, 64);
    });

    test('salt berbeda menghasilkan hash berbeda', () {
      final String a = PasswordHasher.hash('sipbar123', salt: '23100001');
      final String b = PasswordHasher.hash('sipbar123', salt: '23100002');
      expect(a, isNot(b));
    });

    test('verify hanya benar untuk sandi yang cocok', () {
      final String hash = PasswordHasher.hash('sipbar123', salt: '23100001');
      expect(
        PasswordHasher.verify(
          'sipbar123',
          salt: '23100001',
          expectedHash: hash,
        ),
        isTrue,
      );
      expect(
        PasswordHasher.verify('salah', salt: '23100001', expectedHash: hash),
        isFalse,
      );
    });
  });
}
