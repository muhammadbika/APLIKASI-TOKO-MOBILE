import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:toko_andien/core/image_utils.dart';
import 'package:toko_andien/data/models.dart';
import 'package:toko_andien/data/sales_summary.dart';
import 'package:toko_andien/widgets/product_thumbnail.dart';

void main() {
  test(
    'compressImageBytesToBase64 menghasilkan JPEG <= 240x240 dan <= 40 KB',
    () {
      final large = img.Image(width: 800, height: 600);
      for (var y = 0; y < large.height; y++) {
        for (var x = 0; x < large.width; x++) {
          large.setPixelRgb(x, y, (x * 7) % 256, (y * 11) % 256, (x + y) % 256);
        }
      }
      final rawPng = Uint8List.fromList(img.encodePng(large));
      final encoded = compressImageBytesToBase64(rawPng);
      final jpegBytes = base64Decode(encoded);
      final decoded = img.decodeJpg(jpegBytes);

      expect(decoded, isNotNull);
      expect(decoded!.width, lessThanOrEqualTo(maxProductThumbnailSide));
      expect(decoded.height, lessThanOrEqualTo(maxProductThumbnailSide));
      expect(jpegBytes.length, lessThanOrEqualTo(maxProductThumbnailBytes));
    },
  );

  test('tryDecodeBase64Image menangani null, kosong, dan string rusak', () {
    expect(tryDecodeBase64Image(null), isNull);
    expect(tryDecodeBase64Image('   '), isNull);
    expect(tryDecodeBase64Image('bukan-base64!@#'), isNull);
  });

  testWidgets('ProductThumbnail menampilkan fallback ikon dan Image.memory', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductThumbnail(imageBase64: null, width: 64, height: 64),
        ),
      ),
    );
    expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);

    final small = img.Image(width: 16, height: 16);
    img.fill(small, color: img.ColorRgb8(27, 67, 50));
    final b64 = compressImageBytesToBase64(
      Uint8List.fromList(img.encodePng(small)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProductThumbnail(imageBase64: b64, width: 64, height: 64),
        ),
      ),
    );
    expect(find.byType(Image), findsOneWidget);
  });

  test(
    'SalesSummary mendukung ID String Firestore dan array snapshot items',
    () {
      final summary = SalesSummary.fromRows(
        openingCash: 50000,
        transactions: [
          {
            'id': 'trx-a',
            'total': 15000,
            'status': 'completed',
            'items': [
              {
                'product_id': 'prod-1',
                'product_name': 'Kopi',
                'quantity': 2,
                'unit_price': 7500,
                'unit_cost': 5000,
              },
            ],
          },
          {
            'id': 'trx-b',
            'total': 9000,
            'status': 'canceled',
            'items': [
              {
                'product_id': 'prod-2',
                'product_name': 'Teh',
                'quantity': 1,
                'unit_price': 9000,
                'unit_cost': 6000,
              },
            ],
          },
        ],
        mutations: [
          {'transaction_id': 'trx-a', 'amount': 15000, 'source_fund': 'kas_warung'},
          {'transaction_id': 'trx-b', 'amount': 9000, 'source_fund': 'kas_warung'},
          {'transaction_id': null, 'amount': -6000, 'source_fund': 'kas_warung'},
          {'transaction_id': null, 'amount': -4000, 'source_fund': 'uang_pribadi'},
        ],
      );

      expect(summary.omzet, 15000);
      expect(summary.uangMasuk, 15000);
      expect(summary.pengeluaran, 10000);
      expect(summary.saldoKas, 59000);
      expect(summary.perkiraanLaba, 5000);
    },
  );

  test('Product.fromMap/toMap menggunakan field imageBase64 dan bool is_archived', () {
    const product = Product(
      id: 'abc',
      name: 'Gula 1kg',
      price: 16000,
      stock: 8,
      imageBase64: 'AAA=',
      isArchived: true,
    );
    final map = product.toMap();
    expect(map['imageBase64'], 'AAA=');
    expect(map['is_archived'], isTrue);
    expect(map.containsKey('image_path'), isFalse);

    final restored = Product.fromMap(map, id: 'abc');
    expect(restored.id, 'abc');
    expect(restored.imageBase64, 'AAA=');
    expect(restored.isArchived, isTrue);
  });
}
