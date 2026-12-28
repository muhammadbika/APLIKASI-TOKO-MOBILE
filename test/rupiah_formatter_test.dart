import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toko_andien/core/rupiah_formatter.dart';

void main() {
  const formatter = RupiahInputFormatter();

  TextEditingValue format(String text) => formatter.formatEditUpdate(
    const TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
    ),
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    ),
  );

  group('RupiahInputFormatter', () {
    test('menambahkan titik ribuan untuk ribuan dan jutaan', () {
      expect(format('15000').text, '15.000');
      expect(format('1250000').text, '1.250.000');
    });

    test(
      'menghapus pemisah saat digit dihapus dan menjaga kursor di akhir',
      () {
        final value = formatter.formatEditUpdate(
          TextEditingValue(
            text: '15.000',
            selection: const TextSelection.collapsed(offset: 6),
          ),
          TextEditingValue(
            text: '1.500',
            selection: const TextSelection.collapsed(offset: 5),
          ),
        );
        expect(value.text, '1.500');
        expect(value.selection.extentOffset, value.text.length);
      },
    );

    test('input kosong tetap kosong', () {
      expect(format('').text, isEmpty);
    });

    test('karakter non-angka diabaikan', () {
      expect(format('Rp 12a.500').text, '12.500');
    });
  });

  group('parseRupiahToInt', () {
    test('mengurai kosong, ribuan, jutaan, dan karakter non-angka', () {
      expect(parseRupiahToInt(''), 0);
      expect(parseRupiahToInt('15.000'), 15000);
      expect(parseRupiahToInt('1.250.000'), 1250000);
      expect(parseRupiahToInt('Rp 12a.500'), 12500);
    });
  });
}
