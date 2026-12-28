import 'package:flutter_test/flutter_test.dart';
import 'package:toko_andien/data/default_catalog.dart';

void main() {
  test('seluruh katalog default memakai stok 20 dan batas stok 5', () {
    expect(defaultCatalog, isNotEmpty);
    for (final product in defaultCatalog) {
      expect(product.stock, 20, reason: product.name);
      expect(product.minStock, 5, reason: product.name);
      expect(
        product.toMap('2026-12-26T00:00:00').containsKey('imageBase64'),
        true,
      );
      expect(product.toMap('2026-12-26T00:00:00')['imageBase64'], isNull);
    }
  });
}
