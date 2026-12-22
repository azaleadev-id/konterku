import 'package:flutter_test/flutter_test.dart';
import 'package:qq_jaya_cell/core/utils/formatters.dart';

void main() {
  group('formatters', () {
    test('formats rupiah with thousands separators', () {
      expect(formatRupiah(1250000), 'Rp 1.250.000');
      expect(formatRupiah(-5000), '-Rp 5.000');
    });

    test('formats backend datetime in UTC', () {
      final local = DateTime(2026, 10, 5, 7, 30);
      final utc = local.toUtc();
      String two(int value) => value.toString().padLeft(2, '0');

      expect(
        formatBackendUtcDateTime(local),
        '${utc.year}-${two(utc.month)}-${two(utc.day)} '
        '${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}',
      );
    });
  });
}
