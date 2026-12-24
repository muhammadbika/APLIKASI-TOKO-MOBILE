import 'database_helper.dart';
import 'models.dart';
import 'sales_summary.dart';

class ShopRepository {
  ShopRepository({DatabaseHelper? helper})
    : _helper = helper ?? DatabaseHelper.instance;
  final DatabaseHelper _helper;
  String _now() => DateTime.now().toIso8601String();

  Future<int> saveProduct(Product product) async {
    final db = await _helper.database;
    final now = _now();
    final values = product.toMap()
      ..remove('id')
      ..['created_at'] = product.createdAt ?? now
      ..['updated_at'] = now;
    if (product.id == null) return db.insert('products', values);
    await db.update(
      'products',
      values,
      where: 'id = ?',
      whereArgs: [product.id],
    );
    return product.id!;
  }

  Future<List<Product>> getProducts({bool includeArchived = false}) async =>
      (await (await _helper.database).query(
        'products',
        where: includeArchived ? null : 'is_archived = 0',
        orderBy: 'name',
      )).map(Product.fromMap).toList();

  Future<void> setArchived(int productId, bool archived) async {
    await (await _helper.database).update(
      'products',
      {'is_archived': archived ? 1 : 0, 'updated_at': _now()},
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  Future<bool> getRecordStockExpense() async {
    final rows = await (await _helper.database).query(
      'settings',
      columns: ['record_stock_expense'],
      where: 'id = 1',
      limit: 1,
    );
    return rows.isNotEmpty && rows.first['record_stock_expense'] == 1;
  }

  Future<List<SaleTransaction>> getTransactions() async =>
      (await (await _helper.database).query(
        'transactions',
        orderBy: 'created_at DESC, id DESC',
      )).map(SaleTransaction.fromMap).toList();

  Future<SalesSummary> getSalesSummary() async {
    final db = await _helper.database;
    return SalesSummary.fromRows(
      transactions: await db.query('transactions'),
      mutations: await db.query('cash_mutations'),
      items: await db.query('transaction_items'),
    );
  }

  Future<void> setRecordStockExpense(bool enabled) async =>
      (await _helper.database).update('settings', {
        'record_stock_expense': enabled ? 1 : 0,
      }, where: 'id = 1');

  Future<int> checkout({
    required String code,
    required List<CartLine> items,
  }) async {
    if (items.isEmpty) throw ArgumentError('Keranjang kosong.');
    return (await _helper.database).transaction((txn) async {
      final now = _now();
      final total = items.fold<int>(0, (sum, item) => sum + item.subtotal);
      final transactionId = await txn.insert('transactions', {
        'code': code,
        'total': total,
        'status': 'completed',
        'created_at': now,
      });
      for (final item in items) {
        _validateLine(item);
        if (item.productId != null) {
          final rows = await txn.rawUpdate(
            'UPDATE products SET stock = stock - ?, updated_at = ? WHERE id = ? AND stock >= ?',
            [item.quantity, now, item.productId, item.quantity],
          );
          if (rows != 1) {
            throw StateError('Stok tidak cukup untuk ${item.productName}.');
          }
          await txn.insert('stock_logs', {
            'product_id': item.productId,
            'transaction_id': transactionId,
            'type': 'sale',
            'quantity_change': -item.quantity,
            'reason': 'Penjualan $code',
            'created_at': now,
          });
        }
        await txn.insert('transaction_items', {
          'transaction_id': transactionId,
          'product_id': item.productId,
          'product_name': item.productName,
          'quantity': item.quantity,
          'unit_price': item.unitPrice,
          'unit_cost': item.unitCost,
          'subtotal': item.subtotal,
        });
      }
      await txn.insert('cash_mutations', {
        'transaction_id': transactionId,
        'kind': 'sale',
        'amount': total,
        'description': 'Penjualan $code',
        'created_at': now,
      });
      await txn.delete('cart_draft');
      return transactionId;
    });
  }

  Future<void> stockIn({
    required int productId,
    required int quantity,
    required String reason,
    int? costPrice,
    String sourceFund = 'kas_warung',
  }) async {
    if (quantity <= 0 ||
        reason.trim().isEmpty ||
        !{'kas_warung', 'uang_pribadi'}.contains(sourceFund)) {
      throw ArgumentError('Jumlah dan alasan wajib valid.');
    }
    await (await _helper.database).transaction((txn) async {
      final now = _now();
      final changed = await txn.rawUpdate(
        'UPDATE products SET stock = stock + ?, cost_price = COALESCE(?, cost_price), updated_at = ? WHERE id = ?',
        [quantity, costPrice, now, productId],
      );
      if (changed != 1) throw StateError('Barang tidak ditemukan.');
      await txn.insert('stock_logs', {
        'product_id': productId,
        'type': 'stock_in',
        'quantity_change': quantity,
        'reason': reason.trim(),
        'created_at': now,
      });
      final settings = await txn.query(
        'settings',
        columns: ['record_stock_expense'],
        where: 'id = 1',
        limit: 1,
      );
      final product = await txn.query(
        'products',
        columns: ['cost_price', 'name'],
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if ((settings.first['record_stock_expense'] as int) == 1 &&
          sourceFund == 'kas_warung') {
        final cost = costPrice ?? product.first['cost_price'] as int;
        await txn.insert('cash_mutations', {
          'kind': 'warung',
          'amount': -(quantity * cost),
          'source_fund': 'kas_warung',
          'description': 'Belanja stok: ${product.first['name']}',
          'created_at': now,
        });
      }
    });
  }

  Future<void> correctStock({
    required int productId,
    required int physicalStock,
    required String reason,
  }) async {
    if (physicalStock < 0 || reason.trim().isEmpty) {
      throw ArgumentError('Stok fisik dan alasan wajib valid.');
    }
    await (await _helper.database).transaction((txn) async {
      final now = _now();
      final rows = await txn.query(
        'products',
        columns: ['stock'],
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Barang tidak ditemukan.');
      final before = rows.first['stock'] as int;
      await txn.update(
        'products',
        {'stock': physicalStock, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [productId],
      );
      await txn.insert('stock_logs', {
        'product_id': productId,
        'type': 'correction',
        'quantity_change': physicalStock - before,
        'reason': reason.trim(),
        'created_at': now,
      });
    });
  }

  Future<void> editTransaction(int transactionId, List<CartLine> items) async {
    if (items.isEmpty) throw ArgumentError('Transaksi harus memiliki item.');
    await (await _helper.database).transaction((txn) async {
      final current = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );
      if (current.isEmpty || current.first['status'] == 'canceled') {
        throw StateError('Transaksi tidak dapat diedit.');
      }
      final oldItems = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );
      final now = _now();
      final deltas = <int, int>{};
      for (final row in oldItems) {
        final id = row['product_id'] as int?;
        if (id != null) {
          deltas[id] = (deltas[id] ?? 0) + (row['quantity'] as int);
        }
      }
      for (final item in items) {
        _validateLine(item);
        final id = item.productId;
        if (id != null) deltas[id] = (deltas[id] ?? 0) - item.quantity;
      }
      for (final entry in deltas.entries) {
        final rows = await txn.query(
          'products',
          columns: ['stock'],
          where: 'id = ?',
          whereArgs: [entry.key],
          limit: 1,
        );
        if (rows.isEmpty) throw StateError('Barang tidak ditemukan.');
        final next = (rows.first['stock'] as int) + entry.value;
        if (next < 0) {
          throw StateError('Stok tidak cukup untuk mengubah transaksi.');
        }
        await txn.update(
          'products',
          {'stock': next, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [entry.key],
        );
        if (entry.value != 0) {
          await txn.insert('stock_logs', {
            'product_id': entry.key,
            'transaction_id': transactionId,
            'type': 'sale_edit',
            'quantity_change': entry.value,
            'reason': 'Perubahan transaksi',
            'created_at': now,
          });
        }
      }
      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );
      for (final item in items) {
        await txn.insert('transaction_items', {
          'transaction_id': transactionId,
          'product_id': item.productId,
          'product_name': item.productName,
          'quantity': item.quantity,
          'unit_price': item.unitPrice,
          'unit_cost': item.unitCost,
          'subtotal': item.subtotal,
        });
      }
      final total = items.fold<int>(0, (sum, item) => sum + item.subtotal);
      await txn.update(
        'transactions',
        {'total': total, 'status': 'edited', 'edited_at': now},
        where: 'id = ?',
        whereArgs: [transactionId],
      );
      await txn.update(
        'cash_mutations',
        {
          'amount': total,
          'description': 'Penjualan ${current.first['code']} (diedit)',
        },
        where: 'transaction_id = ? AND kind = ?',
        whereArgs: [transactionId, 'sale'],
      );
    });
  }

  Future<void> cancelTransaction(int transactionId) async {
    await (await _helper.database).transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );
      if (rows.isEmpty || rows.first['status'] == 'canceled') {
        throw StateError('Transaksi tidak dapat dibatalkan.');
      }
      final now = _now();
      final items = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );
      for (final item in items) {
        final productId = item['product_id'] as int?;
        if (productId == null) continue;
        final quantity = item['quantity'] as int;
        final changed = await txn.rawUpdate(
          'UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
          [quantity, now, productId],
        );
        if (changed == 1) {
          await txn.insert('stock_logs', {
            'product_id': productId,
            'transaction_id': transactionId,
            'type': 'sale_cancel',
            'quantity_change': quantity,
            'reason': 'Pembatalan ${rows.first['code']}',
            'created_at': now,
          });
        }
      }
      await txn.update(
        'transactions',
        {'status': 'canceled'},
        where: 'id = ?',
        whereArgs: [transactionId],
      );
      await txn.delete(
        'cash_mutations',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );
    });
  }

  Future<void> saveCartDraft(List<CartLine> items) async =>
      (await _helper.database).transaction((txn) async {
        await txn.delete('cart_draft');
        for (final item in items) {
          _validateLine(item);
          await txn.insert('cart_draft', item.toMap());
        }
      });
  Future<List<CartLine>> readCartDraft() async =>
      (await (await _helper.database).query(
        'cart_draft',
        orderBy: 'id',
      )).map(CartLine.fromMap).toList();
  Future<void> clearCartDraft() async =>
      (await _helper.database).delete('cart_draft');

  Future<List<TransactionItem>> getTransactionItems(int transactionId) async =>
      (await (await _helper.database).query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      )).map(TransactionItem.fromMap).toList();
  void _validateLine(CartLine item) {
    if (item.quantity <= 0 || item.unitPrice < 0 || item.unitCost < 0) {
      throw ArgumentError('Jumlah dan harga harus valid.');
    }
  }
}
