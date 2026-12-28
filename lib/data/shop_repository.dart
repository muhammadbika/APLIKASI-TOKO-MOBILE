import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'models.dart';
import 'sales_summary.dart';
import 'default_catalog.dart';

class ShopRepository {
  ShopRepository({FirebaseFirestore? firestore, FirebaseAuth? auth, this._uid})
    : _firestoreOverride = firestore,
      _authOverride = auth;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  String? _uid;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  String _now() => DateTime.now().toIso8601String();

  Future<String> getCurrentUid() => _resolveUid();

  Future<String> _resolveUid() async {
    final cached = _uid;
    if (cached != null && cached.isNotEmpty) return cached;
    final current = _auth.currentUser;
    if (current != null) {
      _uid = current.uid;
      return current.uid;
    }
    final credential = await _auth.signInAnonymously();
    final uid = credential.user?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Gagal membuat sesi anonim Firebase.');
    }
    _uid = uid;
    return uid;
  }

  Future<DocumentReference<Map<String, dynamic>>> _storeDoc() async {
    final uid = await _resolveUid();
    return _firestore.collection('stores').doc(uid);
  }

  Future<CollectionReference<Map<String, dynamic>>> _productsCol() async =>
      (await _storeDoc()).collection('products');

  Future<CollectionReference<Map<String, dynamic>>> _transactionsCol() async =>
      (await _storeDoc()).collection('transactions');

  Future<DocumentReference<Map<String, dynamic>>> _settingsDoc() async =>
      (await _storeDoc()).collection('settings').doc('main');

  Future<DocumentReference<Map<String, dynamic>>> _cartDraftDoc() async =>
      (await _storeDoc()).collection('cart_draft').doc('active');

  bool _isOfflineError(Object error) {
    if (error is FirebaseException) {
      return error.code == 'unavailable' ||
          error.code == 'deadline-exceeded' ||
          error.code == 'network-request-failed';
    }
    return false;
  }

  Future<String> saveProduct(Product product) async {
    final col = await _productsCol();
    final now = _now();
    final values = Map<String, dynamic>.from(product.toMap())
      ..['created_at'] = product.createdAt ?? now
      ..['updated_at'] = now;

    if (product.id == null || product.id!.isEmpty) {
      final ref = col.doc();
      await ref.set(values);
      return ref.id;
    }
    await col.doc(product.id).set(values, SetOptions(merge: true));
    return product.id!;
  }

  Future<List<Product>> getProducts({bool includeArchived = false}) async {
    final col = await _productsCol();
    final snapshot = await col.get();
    final products = snapshot.docs
        .map((doc) => Product.fromMap(doc.data(), id: doc.id))
        .where((p) => includeArchived || !p.isArchived)
        .toList();
    products.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return products;
  }

  /// Seeds the starter catalog only for a genuinely empty, never-seeded store.
  Future<void> seedDefaultCatalogIfNeeded() async {
    final store = await _storeDoc();
    final products = store.collection('products');
    final settings = store.collection('settings').doc('main');
    final settingsSnapshot = await settings.get();
    if (settingsSnapshot.data()?['catalog_seeded'] == true) return;

    final productSnapshot = await products.limit(1).get();
    if (productSnapshot.docs.isNotEmpty) {
      if (!settingsSnapshot.metadata.isFromCache &&
          !productSnapshot.metadata.isFromCache) {
        await settings.set({
          'catalog_seeded': true,
        }, SetOptions(merge: true));
      }
      return;
    }

    final now = _now();
    final batch = _firestore.batch();
    for (final item in defaultCatalog) {
      batch.set(products.doc(), item.toMap(now));
    }
    batch.set(settings, {'catalog_seeded': true}, SetOptions(merge: true));
    await batch.commit();
  }

  /// Fills bundled image paths on matching legacy products that have no photo.
  /// Existing Base64 photos and explicitly selected asset paths are preserved.
  Future<int> migrateDefaultCatalogImagePaths() async {
    final store = await _storeDoc();
    final settings = store.collection('settings').doc('main');
    final settingsSnapshot = await settings.get();
    if (settingsSnapshot.data()?['catalog_images_migrated'] == true) return 0;

    final products = store.collection('products');
    final snapshot = await products.get();
    final canMarkMigrationComplete =
        !settingsSnapshot.metadata.isFromCache &&
        !snapshot.metadata.isFromCache;
    final updates = snapshot.docs.where((doc) {
      final data = doc.data();
      final name = (data['name'] as String? ?? '').trim().toLowerCase();
      final base64 = data['imageBase64'] is String
          ? (data['imageBase64'] as String).trim()
          : '';
      final assetPath = data['imageAssetPath'] is String
          ? (data['imageAssetPath'] as String).trim()
          : '';
      return defaultCatalogImageByName.containsKey(name) &&
          base64.isEmpty && assetPath.isEmpty;
    }).toList();
    if (updates.isEmpty) {
      if (canMarkMigrationComplete) {
        await settings.set({
          'catalog_images_migrated': true,
        }, SetOptions(merge: true));
      }
      return 0;
    }

    for (var offset = 0; offset < updates.length; offset += 450) {
      final batch = _firestore.batch();
      final end = (offset + 450).clamp(0, updates.length);
      for (final doc in updates.sublist(offset, end)) {
        final name = (doc.data()['name'] as String).trim().toLowerCase();
        batch.update(doc.reference, {
          'imageAssetPath': defaultCatalogImageByName[name],
        });
      }
      await batch.commit();
    }
    if (canMarkMigrationComplete) {
      await settings.set({
        'catalog_images_migrated': true,
      }, SetOptions(merge: true));
    }
    return updates.length;
  }

  /// Adds catalog entries whose names are not already present in the store.
  Future<int> addMissingDefaultCatalogItems() async {
    final store = await _storeDoc();
    final products = store.collection('products');
    final existing = await products.get();
    final names = existing.docs
        .map(
          (doc) => (doc.data()['name'] as String? ?? '').trim().toLowerCase(),
        )
        .where((name) => name.isNotEmpty)
        .toSet();
    final missing = defaultCatalog
        .where((item) => !names.contains(item.name.trim().toLowerCase()))
        .toList();
    if (missing.isEmpty) return 0;

    final now = _now();
    for (var offset = 0; offset < missing.length; offset += 450) {
      final batch = _firestore.batch();
      final end = (offset + 450).clamp(0, missing.length);
      for (final item in missing.sublist(offset, end)) {
        batch.set(products.doc(), item.toMap(now));
      }
      await batch.commit();
    }
    await store.collection('settings').doc('main').set({
      'catalog_seeded': true,
    }, SetOptions(merge: true));
    return missing.length;
  }

  Future<bool> hasAdjustedCatalogInitialStock() async {
    final settings = await (await _settingsDoc()).get();
    return settings.data()?['catalog_initial_stock_adjusted'] == true;
  }

  /// Raises existing products below 20 and writes matching correction logs.
  /// This action is guarded by a settings marker and never creates cash entries.
  Future<int> adjustCatalogInitialStockToTwenty() async {
    final store = await _storeDoc();
    final products = store.collection('products');
    final settingsRef = store.collection('settings').doc('main');
    final settingsSnapshot = await settingsRef.get();
    if (settingsSnapshot.data()?['catalog_initial_stock_adjusted'] == true) {
      return 0;
    }

    final snapshot = await products.get();
    final lowStockDocs = snapshot.docs
        .where((doc) => _asInt(doc.data()['stock']) < 20)
        .toList();
    final now = _now();
    if (lowStockDocs.isEmpty) {
      final batch = _firestore.batch();
      batch.set(settingsRef, {
        'catalog_initial_stock_adjusted': true,
      }, SetOptions(merge: true));
      await batch.commit();
      return 0;
    }

    // Each product needs two writes. Keep every batch below Firestore's 500 limit.
    for (var offset = 0; offset < lowStockDocs.length; offset += 220) {
      final end = (offset + 220).clamp(0, lowStockDocs.length);
      final docs = lowStockDocs.sublist(offset, end);
      final batch = _firestore.batch();
      for (final product in docs) {
        final currentStock = _asInt(product.data()['stock']);
        batch.update(product.reference, {'stock': 20, 'updated_at': now});
        batch.set(
          store.collection('stock_logs').doc('initial_stock_20_${product.id}'),
          {
            'product_id': product.id,
            'type': 'correction',
            'quantity_change': 20 - currentStock,
            'stock_after': 20,
            'reason': 'Stok awal katalog',
            'created_at': now,
          },
        );
      }
      if (end == lowStockDocs.length) {
        batch.set(settingsRef, {
          'catalog_initial_stock_adjusted': true,
        }, SetOptions(merge: true));
      }
      await batch.commit();
    }
    return lowStockDocs.length;
  }

  Future<void> setArchived(String productId, bool archived) async {
    final col = await _productsCol();
    await col.doc(productId).set({
      'is_archived': archived,
      'updated_at': _now(),
    }, SetOptions(merge: true));
  }

  Future<AppSettings> getSettings() async {
    final doc = await (await _settingsDoc()).get();
    final data = doc.data();
    if (data == null) return const AppSettings();
    return AppSettings.fromMap(data);
  }

  Future<void> saveSettings(AppSettings settings) async {
    final ref = await _settingsDoc();
    await ref.set(settings.toMap(), SetOptions(merge: true));
  }

  static const _backupCollections = <String>[
    'products',
    'transactions',
    'cash_mutations',
    'stock_logs',
    'settings',
    'cart_draft',
  ];

  Future<Map<String, Object?>> createBackupData({
    bool updateLastBackup = true,
  }) async {
    final store = await _storeDoc();
    final createdAt = _now();
    if (updateLastBackup) {
      await store.collection('settings').doc('main').set({
        'last_backup_at': createdAt,
      }, SetOptions(merge: true));
    }

    final snapshots = await Future.wait(
      _backupCollections.map((name) => store.collection(name).get()),
    );
    final collections = <String, Object?>{};
    for (var i = 0; i < _backupCollections.length; i++) {
      collections[_backupCollections[i]] = [
        for (final doc in snapshots[i].docs)
          {'id': doc.id, 'data': Map<String, Object?>.from(doc.data())},
      ];
    }
    return {
      'format': 'toko_andien_backup',
      'version': 1,
      'created_at': createdAt,
      'collections': collections,
    };
  }

  Future<void> restoreBackupData(Map<String, Object?> backup) async {
    final collectionsRaw = backup['collections'];
    if (backup['format'] != 'toko_andien_backup' ||
        backup['version'] != 1 ||
        collectionsRaw is! Map) {
      throw const FormatException('Format cadangan tidak dikenali.');
    }

    final parsed = <String, List<MapEntry<String, Map<String, dynamic>>>>{};
    for (final name in _backupCollections) {
      final rawRows = collectionsRaw[name];
      if (rawRows is! List) {
        throw FormatException('Data $name tidak lengkap.');
      }
      final rows = <MapEntry<String, Map<String, dynamic>>>[];
      for (final raw in rawRows) {
        if (raw is! Map || raw['id'] is! String || raw['data'] is! Map) {
          throw FormatException('Data $name tidak valid.');
        }
        rows.add(
          MapEntry(
            raw['id'] as String,
            Map<String, dynamic>.from(raw['data'] as Map),
          ),
        );
      }
      parsed[name] = rows;
    }

    final store = await _storeDoc();
    final oldSnapshots = await Future.wait(
      _backupCollections.map((name) => store.collection(name).get()),
    );
    final operations =
        <
          ({
            DocumentReference<Map<String, dynamic>> ref,
            Map<String, dynamic>? data,
          })
        >[];
    for (var i = 0; i < _backupCollections.length; i++) {
      final collection = store.collection(_backupCollections[i]);
      for (final doc in oldSnapshots[i].docs) {
        operations.add((ref: doc.reference, data: null));
      }
      for (final row in parsed[_backupCollections[i]]!) {
        operations.add((ref: collection.doc(row.key), data: row.value));
      }
    }

    // Firestore limits each WriteBatch to 500 writes; keep margin for SDK bookkeeping.
    for (var offset = 0; offset < operations.length; offset += 450) {
      final batch = _firestore.batch();
      final end = (offset + 450).clamp(0, operations.length);
      for (final operation in operations.sublist(offset, end)) {
        final data = operation.data;
        if (data == null) {
          batch.delete(operation.ref);
        } else {
          batch.set(operation.ref, data);
        }
      }
      await batch.commit();
    }
  }

  Future<bool> getRecordStockExpense() async =>
      (await getSettings()).recordStockExpense;

  Future<void> setRecordStockExpense(bool enabled) async {
    final ref = await _settingsDoc();
    await ref.set({'record_stock_expense': enabled}, SetOptions(merge: true));
  }

  Future<List<SaleTransaction>> getTransactions({
    DateTime? start,
    DateTime? end,
  }) async {
    Query<Map<String, dynamic>> query = await _transactionsCol();
    if (start != null) {
      query = query.where(
        'created_at',
        isGreaterThanOrEqualTo: start.toIso8601String(),
      );
    }
    if (end != null) {
      query = query.where('created_at', isLessThan: end.toIso8601String());
    }
    final snapshot = await query.get();
    final list = snapshot.docs
        .map((doc) => SaleTransaction.fromMap(doc.data(), id: doc.id))
        .toList();
    list.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);
      if (byDate != 0) return byDate;
      return (b.id ?? '').compareTo(a.id ?? '');
    });
    return list;
  }

  Future<SaleTransaction?> getTransactionById(String transactionId) async {
    final doc = await (await _transactionsCol()).doc(transactionId).get();
    final data = doc.data();
    if (data == null) return null;
    return SaleTransaction.fromMap(data, id: doc.id);
  }

  Future<List<CashMutation>> getCashMutations({
    DateTime? start,
    DateTime? end,
  }) async {
    final store = await _storeDoc();
    Query<Map<String, dynamic>> query = store.collection('cash_mutations');
    if (start != null) {
      query = query.where(
        'created_at',
        isGreaterThanOrEqualTo: start.toIso8601String(),
      );
    }
    if (end != null) {
      query = query.where('created_at', isLessThan: end.toIso8601String());
    }
    final snapshot = await query.get();
    final list = snapshot.docs
        .map((doc) => CashMutation.fromMap(doc.data(), id: doc.id))
        .toList();
    list.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);
      if (byDate != 0) return byDate;
      return (b.id ?? '').compareTo(a.id ?? '');
    });
    return list;
  }

  Future<String> addManualCashMutation({
    required String type,
    required String kind,
    required String title,
    required int amount,
    String sourceFund = 'kas_warung',
  }) async {
    if (amount <= 0 ||
        title.trim().isEmpty ||
        !{'in', 'out'}.contains(type) ||
        !{'kas_warung', 'uang_pribadi'}.contains(sourceFund)) {
      throw ArgumentError('Judul dan nominal wajib valid.');
    }
    final store = await _storeDoc();
    final ref = store.collection('cash_mutations').doc();
    final signedAmount = type == 'in' ? amount : -amount;
    await ref.set({
      'transaction_id': null,
      'stock_log_id': null,
      'type': type,
      'kind': kind,
      'amount': signedAmount,
      'description': title.trim(),
      'source_fund': sourceFund,
      'created_at': _now(),
    });
    return ref.id;
  }

  Future<int> getCurrentCashBalance() async {
    final store = await _storeDoc();
    final results = await Future.wait([
      store.collection('settings').doc('main').get(),
      store.collection('cash_mutations').get(),
    ]);
    final settingsDoc = results[0] as DocumentSnapshot<Map<String, dynamic>>;
    final mutSnap = results[1] as QuerySnapshot<Map<String, dynamic>>;
    final openingCash = settingsDoc.data() == null
        ? 0
        : AppSettings.fromMap(settingsDoc.data()!).openingCash;
    var balance = openingCash;
    for (final doc in mutSnap.docs) {
      final m = CashMutation.fromMap(doc.data(), id: doc.id);
      if (m.affectsCashBalance) balance += m.amount;
    }
    return balance;
  }

  Future<FinancialReport> getFinancialReport({
    required DateTime start,
    required DateTime end,
  }) async {
    final store = await _storeDoc();
    final results = await Future.wait([
      getTransactions(start: start, end: end),
      getCashMutations(end: end),
      store.collection('settings').doc('main').get(),
    ]);
    final transactions = results[0] as List<SaleTransaction>;
    final mutationsUpToEnd = results[1] as List<CashMutation>;
    final settingsDoc = results[2] as DocumentSnapshot<Map<String, dynamic>>;
    final openingCash = settingsDoc.data() == null
        ? 0
        : AppSettings.fromMap(settingsDoc.data()!).openingCash;
    return FinancialReport.fromData(
      periodTransactions: transactions,
      mutationsUpToEnd: mutationsUpToEnd,
      periodStart: start,
      periodEnd: end,
      openingCash: openingCash,
    );
  }

  Future<Map<String, Product>> getProductsByIds(
    Iterable<String> productIds,
  ) async {
    final uniqueIds = {
      for (final id in productIds)
        if (id.isNotEmpty) id,
    };
    if (uniqueIds.isEmpty) return const {};
    final col = await _productsCol();
    final entries = await Future.wait(
      uniqueIds.map((id) async {
        final doc = await col.doc(id).get();
        final data = doc.data();
        if (!doc.exists || data == null) return null;
        return MapEntry(id, Product.fromMap(data, id: doc.id));
      }),
    );
    return {
      for (final entry in entries)
        if (entry != null) entry.key: entry.value,
    };
  }

  Future<Map<String, String?>> getProductImageMap(
    Iterable<String> productIds,
  ) async {
    final uniqueIds = {
      for (final id in productIds)
        if (id.isNotEmpty) id,
    };
    if (uniqueIds.isEmpty) return const {};
    final col = await _productsCol();
    final entries = await Future.wait(
      uniqueIds.map((id) async {
        final doc = await col.doc(id).get();
        return MapEntry(id, doc.data()?['imageBase64'] as String?);
      }),
    );
    return Map<String, String?>.fromEntries(entries);
  }

  Future<List<TransactionItem>> getTransactionItems(
    String transactionId,
  ) async {
    final doc = await (await _transactionsCol()).doc(transactionId).get();
    final data = doc.data();
    if (data == null) return const [];
    return SaleTransaction.fromMap(data, id: doc.id).items;
  }

  Future<SalesSummary> getSalesSummary() async {
    final store = await _storeDoc();
    final results = await Future.wait([
      store.collection('transactions').get(),
      store.collection('cash_mutations').get(),
      store.collection('settings').doc('main').get(),
    ]);
    final trxSnap = results[0] as QuerySnapshot<Map<String, dynamic>>;
    final mutSnap = results[1] as QuerySnapshot<Map<String, dynamic>>;
    final settingsDoc = results[2] as DocumentSnapshot<Map<String, dynamic>>;

    final settings = settingsDoc.data() == null
        ? const AppSettings()
        : AppSettings.fromMap(settingsDoc.data()!);

    final trxRows = trxSnap.docs.map((doc) {
      final data = Map<String, Object?>.from(doc.data());
      data['id'] = doc.id;
      return data;
    }).toList();
    final mutRows = mutSnap.docs.map((doc) {
      final data = Map<String, Object?>.from(doc.data());
      data['id'] = doc.id;
      return data;
    }).toList();

    return SalesSummary.fromRows(
      transactions: trxRows,
      mutations: mutRows,
      openingCash: settings.openingCash,
    );
  }

  Future<String> checkout({
    String? code,
    required List<CartLine> items,
    String paymentMethod = 'tunai',
    int? amountReceived,
    int? changeAmount,
    bool allowNegativeStock = false,
  }) async {
    final result = await checkoutWithReceipt(
      code: code,
      items: items,
      paymentMethod: paymentMethod,
      amountReceived: amountReceived,
      changeAmount: changeAmount,
      allowNegativeStock: allowNegativeStock,
    );
    return result.transactionId;
  }

  Future<CheckoutResult> checkoutWithReceipt({
    String? code,
    required List<CartLine> items,
    String paymentMethod = 'tunai',
    int? amountReceived,
    int? changeAmount,
    bool allowNegativeStock = false,
  }) async {
    if (items.isEmpty) throw ArgumentError('Keranjang kosong.');
    if (paymentMethod != 'tunai' && paymentMethod != 'non_tunai') {
      throw ArgumentError('Metode pembayaran tidak valid.');
    }
    for (final item in items) {
      _validateLine(item);
    }

    final total = items.fold<int>(0, (acc, item) => acc + item.subtotal);
    final received = paymentMethod == 'non_tunai'
        ? total
        : (amountReceived ?? total);
    if (paymentMethod == 'tunai' && received < total) {
      throw ArgumentError('Uang diterima kurang.');
    }
    final change = paymentMethod == 'non_tunai'
        ? 0
        : (changeAmount ?? (received - total));
    if (change < 0) {
      throw ArgumentError('Kembalian tidak valid.');
    }

    final store = await _storeDoc();
    final trxRef = store.collection('transactions').doc();
    final settingsRef = store.collection('settings').doc('main');
    final draftRef = store.collection('cart_draft').doc('active');
    final saleMutationRef = store
        .collection('cash_mutations')
        .doc('sale_${trxRef.id}');
    final productIds = <String>{
      for (final item in items)
        if (item.productId != null && item.productId!.isNotEmpty)
          item.productId!,
    }.toList();
    final now = _now();

    Future<CheckoutResult> executeWithBatch() async {
      final settingsSnap = await settingsRef.get();
      final settings = settingsSnap.data() == null
          ? const AppSettings()
          : AppSettings.fromMap(settingsSnap.data()!);
      final productDataById = <String, Map<String, dynamic>>{};
      for (final id in productIds) {
        final snap = await store.collection('products').doc(id).get();
        if (!snap.exists || snap.data() == null) {
          throw StateError('Barang tidak ditemukan.');
        }
        productDataById[id] = snap.data()!;
      }

      final nextSeq = settings.trxSeq + 1;
      final trxCode = code != null && code.trim().isNotEmpty
          ? code.trim()
          : '#TRX-${nextSeq.toString().padLeft(3, '0')}';

      final runningStocks = <String, int>{
        for (final entry in productDataById.entries)
          entry.key: _asInt(entry.value['stock']),
      };
      final deltas = <String, int>{};
      var hasNegativeStockWarning = false;

      for (final item in items) {
        final id = item.productId;
        if (id == null || id.isEmpty) continue;
        final current = runningStocks[id]!;
        final next = current - item.quantity;
        if (next < 0 && !allowNegativeStock) {
          throw StateError('Stok tidak cukup untuk ${item.productName}.');
        }
        if (next < 0) hasNegativeStockWarning = true;
        runningStocks[id] = next;
        deltas[id] = (deltas[id] ?? 0) - item.quantity;
      }

      final batch = _firestore.batch();
      batch.set(settingsRef, {'trx_seq': nextSeq}, SetOptions(merge: true));

      final itemMaps = _buildItemSnapshots(items, trxRef.id);
      batch.set(trxRef, {
        'code': trxCode,
        'payment_method': paymentMethod,
        'total': total,
        'amount_received': received,
        'change_amount': change,
        'status': 'completed',
        'items': itemMaps,
        'created_at': now,
        'edited_at': null,
        'canceled_at': null,
      });

      for (final entry in deltas.entries) {
        final productRef = store.collection('products').doc(entry.key);
        batch.update(productRef, {
          'stock': FieldValue.increment(entry.value),
          'updated_at': now,
        });
      }

      final logRunning = <String, int>{
        for (final entry in productDataById.entries)
          entry.key: _asInt(entry.value['stock']),
      };
      for (final item in items) {
        final id = item.productId;
        if (id == null || id.isEmpty) continue;
        final next = logRunning[id]! - item.quantity;
        logRunning[id] = next;
        batch.set(store.collection('stock_logs').doc(), {
          'product_id': id,
          'transaction_id': trxRef.id,
          'type': 'sale',
          'quantity_change': -item.quantity,
          'stock_after': next,
          'reason': 'Penjualan $trxCode',
          'created_at': now,
        });
      }

      batch.set(saleMutationRef, {
        'transaction_id': trxRef.id,
        'type': 'in',
        'kind': 'sale',
        'amount': total,
        'description': 'Penjualan $trxCode',
        'source_fund': 'kas_warung',
        'created_at': now,
      });
      batch.delete(draftRef);
      await batch.commit();

      return CheckoutResult(
        transactionId: trxRef.id,
        trxCode: trxCode,
        paymentMethod: paymentMethod,
        totalAmount: total,
        amountReceived: received,
        changeAmount: change,
        createdAt: now,
        items: List<CartLine>.unmodifiable(items),
        settings: settings,
        hasNegativeStockWarning: hasNegativeStockWarning,
      );
    }

    try {
      return await _firestore.runTransaction((txn) async {
        // 1. All reads first.
        final settingsSnap = await txn.get(settingsRef);
        final settings = settingsSnap.data() == null
            ? const AppSettings()
            : AppSettings.fromMap(settingsSnap.data()!);

        final productDataById = <String, Map<String, dynamic>>{};
        for (final id in productIds) {
          final snap = await txn.get(store.collection('products').doc(id));
          if (!snap.exists || snap.data() == null) {
            throw StateError('Barang tidak ditemukan.');
          }
          productDataById[id] = snap.data()!;
        }

        // 2. Validate & compute.
        final nextSeq = settings.trxSeq + 1;
        final trxCode = code != null && code.trim().isNotEmpty
            ? code.trim()
            : '#TRX-${nextSeq.toString().padLeft(3, '0')}';

        final runningStocks = <String, int>{
          for (final entry in productDataById.entries)
            entry.key: _asInt(entry.value['stock']),
        };
        var hasNegativeStockWarning = false;
        final logEntries = <Map<String, dynamic>>[];

        for (final item in items) {
          final id = item.productId;
          if (id == null || id.isEmpty) continue;
          final current = runningStocks[id]!;
          final next = current - item.quantity;
          if (next < 0 && !allowNegativeStock) {
            throw StateError('Stok tidak cukup untuk ${item.productName}.');
          }
          if (next < 0) hasNegativeStockWarning = true;
          runningStocks[id] = next;
          logEntries.add({
            'product_id': id,
            'transaction_id': trxRef.id,
            'type': 'sale',
            'quantity_change': -item.quantity,
            'stock_after': next,
            'reason': 'Penjualan $trxCode',
            'created_at': now,
          });
        }

        // 3. All writes.
        txn.set(settingsRef, {'trx_seq': nextSeq}, SetOptions(merge: true));

        final itemMaps = _buildItemSnapshots(items, trxRef.id);
        txn.set(trxRef, {
          'code': trxCode,
          'payment_method': paymentMethod,
          'total': total,
          'amount_received': received,
          'change_amount': change,
          'status': 'completed',
          'items': itemMaps,
          'created_at': now,
          'edited_at': null,
          'canceled_at': null,
        });

        for (final id in productIds) {
          txn.update(store.collection('products').doc(id), {
            'stock': runningStocks[id]!,
            'updated_at': now,
          });
        }
        for (final log in logEntries) {
          txn.set(store.collection('stock_logs').doc(), log);
        }

        txn.set(saleMutationRef, {
          'transaction_id': trxRef.id,
          'type': 'in',
          'kind': 'sale',
          'amount': total,
          'description': 'Penjualan $trxCode',
          'source_fund': 'kas_warung',
          'created_at': now,
        });
        txn.delete(draftRef);

        return CheckoutResult(
          transactionId: trxRef.id,
          trxCode: trxCode,
          paymentMethod: paymentMethod,
          totalAmount: total,
          amountReceived: received,
          changeAmount: change,
          createdAt: now,
          items: List<CartLine>.unmodifiable(items),
          settings: settings,
          hasNegativeStockWarning: hasNegativeStockWarning,
        );
      });
    } catch (error) {
      if (_isOfflineError(error)) {
        return executeWithBatch();
      }
      rethrow;
    }
  }

  Future<void> stockIn({
    required String productId,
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

    final store = await _storeDoc();
    final productRef = store.collection('products').doc(productId);
    final settingsRef = store.collection('settings').doc('main');
    final logRef = store.collection('stock_logs').doc();
    final mutationRef = store.collection('cash_mutations').doc();
    final now = _now();
    final trimmedReason = reason.trim();

    Future<void> executeWithBatch() async {
      final productSnap = await productRef.get();
      if (!productSnap.exists || productSnap.data() == null) {
        throw StateError('Barang tidak ditemukan.');
      }
      final settingsSnap = await settingsRef.get();
      final settings = settingsSnap.data() == null
          ? const AppSettings()
          : AppSettings.fromMap(settingsSnap.data()!);
      final productData = productSnap.data()!;
      final nextStock = _asInt(productData['stock']) + quantity;
      final unitCost =
          costPrice ?? _asNullableInt(productData['cost_price']) ?? 0;
      final totalCost = quantity * unitCost;

      final batch = _firestore.batch();
      final productUpdate = <String, dynamic>{
        'stock': FieldValue.increment(quantity),
        'updated_at': now,
      };
      if (costPrice != null) {
        productUpdate['cost_price'] = costPrice;
      }
      batch.update(productRef, productUpdate);
      batch.set(logRef, {
        'product_id': productId,
        'type': 'stock_in',
        'quantity_change': quantity,
        'stock_after': nextStock,
        'total_cost': totalCost,
        'reason': trimmedReason,
        'created_at': now,
      });
      if (settings.recordStockExpense && sourceFund == 'kas_warung') {
        batch.set(mutationRef, {
          'stock_log_id': logRef.id,
          'type': 'out',
          'kind': 'stock_purchase',
          'amount': -totalCost,
          'source_fund': 'kas_warung',
          'description': 'Belanja stok: ${productData['name'] ?? ''}',
          'created_at': now,
        });
      }
      await batch.commit();
    }

    try {
      await _firestore.runTransaction((txn) async {
        final productSnap = await txn.get(productRef);
        if (!productSnap.exists || productSnap.data() == null) {
          throw StateError('Barang tidak ditemukan.');
        }
        final settingsSnap = await txn.get(settingsRef);
        final settings = settingsSnap.data() == null
            ? const AppSettings()
            : AppSettings.fromMap(settingsSnap.data()!);
        final productData = productSnap.data()!;
        final nextStock = _asInt(productData['stock']) + quantity;
        final unitCost =
            costPrice ?? _asNullableInt(productData['cost_price']) ?? 0;
        final totalCost = quantity * unitCost;

        final productUpdate = <String, dynamic>{
          'stock': nextStock,
          'updated_at': now,
        };
        if (costPrice != null) {
          productUpdate['cost_price'] = costPrice;
        }
        txn.update(productRef, productUpdate);
        txn.set(logRef, {
          'product_id': productId,
          'type': 'stock_in',
          'quantity_change': quantity,
          'stock_after': nextStock,
          'total_cost': totalCost,
          'reason': trimmedReason,
          'created_at': now,
        });
        if (settings.recordStockExpense && sourceFund == 'kas_warung') {
          txn.set(mutationRef, {
            'stock_log_id': logRef.id,
            'type': 'out',
            'kind': 'stock_purchase',
            'amount': -totalCost,
            'source_fund': 'kas_warung',
            'description': 'Belanja stok: ${productData['name'] ?? ''}',
            'created_at': now,
          });
        }
      });
    } catch (error) {
      if (_isOfflineError(error)) {
        await executeWithBatch();
        return;
      }
      rethrow;
    }
  }

  Future<void> correctStock({
    required String productId,
    required int physicalStock,
    required String reason,
  }) async {
    if (physicalStock < 0 || reason.trim().isEmpty) {
      throw ArgumentError('Stok fisik dan alasan wajib valid.');
    }

    final store = await _storeDoc();
    final productRef = store.collection('products').doc(productId);
    final logRef = store.collection('stock_logs').doc();
    final now = _now();
    final trimmedReason = reason.trim();

    Future<void> executeWithBatch() async {
      final snap = await productRef.get();
      if (!snap.exists || snap.data() == null) {
        throw StateError('Barang tidak ditemukan.');
      }
      final before = _asInt(snap.data()!['stock']);
      final batch = _firestore.batch();
      batch.update(productRef, {'stock': physicalStock, 'updated_at': now});
      batch.set(logRef, {
        'product_id': productId,
        'type': 'correction',
        'quantity_change': physicalStock - before,
        'stock_after': physicalStock,
        'reason': trimmedReason,
        'created_at': now,
      });
      await batch.commit();
    }

    try {
      await _firestore.runTransaction((txn) async {
        final snap = await txn.get(productRef);
        if (!snap.exists || snap.data() == null) {
          throw StateError('Barang tidak ditemukan.');
        }
        final before = _asInt(snap.data()!['stock']);
        txn.update(productRef, {'stock': physicalStock, 'updated_at': now});
        txn.set(logRef, {
          'product_id': productId,
          'type': 'correction',
          'quantity_change': physicalStock - before,
          'stock_after': physicalStock,
          'reason': trimmedReason,
          'created_at': now,
        });
      });
    } catch (error) {
      if (_isOfflineError(error)) {
        await executeWithBatch();
        return;
      }
      rethrow;
    }
  }

  Future<void> editTransaction(
    String transactionId,
    List<CartLine> items, {
    bool allowNegativeStock = false,
  }) async {
    if (items.isEmpty) throw ArgumentError('Transaksi harus memiliki item.');
    for (final item in items) {
      _validateLine(item);
    }

    final store = await _storeDoc();
    final trxRef = store.collection('transactions').doc(transactionId);
    final saleMutationRef = store
        .collection('cash_mutations')
        .doc('sale_$transactionId');
    final now = _now();
    final newTotal = items.fold<int>(0, (acc, item) => acc + item.subtotal);

    Future<void> apply({
      required Map<String, dynamic> currentData,
      required Map<String, int> currentStocks,
      required bool useIncrement,
      required void Function(
        DocumentReference<Map<String, dynamic>>,
        Map<String, dynamic>,
      )
      setDoc,
      required void Function(
        DocumentReference<Map<String, dynamic>>,
        Map<String, dynamic>,
      )
      updateDoc,
    }) async {
      final oldItemsRaw = currentData['items'];
      final oldItems = oldItemsRaw is List ? oldItemsRaw : const [];
      final deltas = <String, int>{};

      for (final raw in oldItems) {
        if (raw is Map) {
          final id = raw['product_id']?.toString();
          if (id != null && id.isNotEmpty) {
            deltas[id] = (deltas[id] ?? 0) + _asInt(raw['quantity']);
          }
        }
      }
      for (final item in items) {
        final id = item.productId;
        if (id != null && id.isNotEmpty) {
          deltas[id] = (deltas[id] ?? 0) - item.quantity;
        }
      }

      for (final entry in deltas.entries) {
        if (!currentStocks.containsKey(entry.key)) {
          throw StateError('Barang tidak ditemukan.');
        }
        final next = currentStocks[entry.key]! + entry.value;
        if (next < 0 && !allowNegativeStock) {
          throw StateError('Stok tidak cukup untuk mengubah transaksi.');
        }
        updateDoc(store.collection('products').doc(entry.key), {
          'stock': useIncrement ? FieldValue.increment(entry.value) : next,
          'updated_at': now,
        });
        if (entry.value != 0) {
          setDoc(store.collection('stock_logs').doc(), {
            'product_id': entry.key,
            'transaction_id': transactionId,
            'type': 'sale_edit',
            'quantity_change': entry.value,
            'stock_after': next,
            'reason': 'Perubahan transaksi',
            'created_at': now,
          });
        }
      }

      final paymentMethod = currentData['payment_method'] as String? ?? 'tunai';
      final previousReceived = _asInt(currentData['amount_received']);
      final nextReceived =
          paymentMethod == 'non_tunai' || previousReceived < newTotal
          ? newTotal
          : previousReceived;
      final nextChange = paymentMethod == 'non_tunai'
          ? 0
          : nextReceived - newTotal;

      updateDoc(trxRef, {
        'total': newTotal,
        'amount_received': nextReceived,
        'change_amount': nextChange,
        'status': 'edited',
        'edited_at': now,
        'items': _buildItemSnapshots(items, transactionId),
      });

      final trxCode = currentData['code'] as String? ?? transactionId;
      setDoc(saleMutationRef, {
        'transaction_id': transactionId,
        'type': 'in',
        'kind': 'sale',
        'amount': newTotal,
        'description': 'Penjualan $trxCode (diedit)',
        'source_fund': 'kas_warung',
        'created_at': currentData['created_at'] as String? ?? now,
      });
    }

    Future<void> executeWithBatch() async {
      final trxSnap = await trxRef.get();
      final currentData = trxSnap.data();
      if (currentData == null || currentData['status'] == 'canceled') {
        throw StateError('Transaksi tidak dapat diedit.');
      }
      final ids = _collectProductIds(currentData['items'], items);
      final currentStocks = <String, int>{};
      for (final id in ids) {
        final snap = await store.collection('products').doc(id).get();
        if (snap.exists && snap.data() != null) {
          currentStocks[id] = _asInt(snap.data()!['stock']);
        }
      }
      final batch = _firestore.batch();
      await apply(
        currentData: currentData,
        currentStocks: currentStocks,
        useIncrement: true,
        setDoc: (ref, data) => batch.set(ref, data, SetOptions(merge: true)),
        updateDoc: (ref, data) => batch.update(ref, data),
      );
      await batch.commit();
    }

    try {
      await _firestore.runTransaction((txn) async {
        final trxSnap = await txn.get(trxRef);
        final currentData = trxSnap.data();
        if (currentData == null || currentData['status'] == 'canceled') {
          throw StateError('Transaksi tidak dapat diedit.');
        }
        final ids = _collectProductIds(currentData['items'], items);
        final currentStocks = <String, int>{};
        for (final id in ids) {
          final snap = await txn.get(store.collection('products').doc(id));
          if (snap.exists && snap.data() != null) {
            currentStocks[id] = _asInt(snap.data()!['stock']);
          }
        }
        await apply(
          currentData: currentData,
          currentStocks: currentStocks,
          useIncrement: false,
          setDoc: (ref, data) => txn.set(ref, data, SetOptions(merge: true)),
          updateDoc: (ref, data) => txn.update(ref, data),
        );
      });
    } catch (error) {
      if (_isOfflineError(error)) {
        await executeWithBatch();
        return;
      }
      rethrow;
    }
  }

  Future<void> cancelTransaction(String transactionId) async {
    final store = await _storeDoc();
    final trxRef = store.collection('transactions').doc(transactionId);
    final saleMutationRef = store
        .collection('cash_mutations')
        .doc('sale_$transactionId');
    final now = _now();

    Future<void> executeWithBatch() async {
      final trxSnap = await trxRef.get();
      final data = trxSnap.data();
      if (data == null || data['status'] == 'canceled') {
        throw StateError('Transaksi tidak dapat dibatalkan.');
      }
      final rawItems = data['items'] is List ? data['items'] as List : const [];
      final deltas = _sumOldItemQuantities(rawItems);
      final currentStocks = <String, int>{};
      for (final id in deltas.keys) {
        final snap = await store.collection('products').doc(id).get();
        if (snap.exists && snap.data() != null) {
          currentStocks[id] = _asInt(snap.data()!['stock']);
        }
      }
      final trxCode = data['code'] as String? ?? transactionId;
      final batch = _firestore.batch();
      for (final entry in deltas.entries) {
        final before = currentStocks[entry.key];
        if (before == null) continue;
        final next = before + entry.value;
        batch.update(store.collection('products').doc(entry.key), {
          'stock': FieldValue.increment(entry.value),
          'updated_at': now,
        });
        batch.set(store.collection('stock_logs').doc(), {
          'product_id': entry.key,
          'transaction_id': transactionId,
          'type': 'sale_cancel',
          'quantity_change': entry.value,
          'stock_after': next,
          'reason': 'Pembatalan $trxCode',
          'created_at': now,
        });
      }
      batch.update(trxRef, {'status': 'canceled', 'canceled_at': now});
      batch.delete(saleMutationRef);
      await batch.commit();
    }

    try {
      await _firestore.runTransaction((txn) async {
        final trxSnap = await txn.get(trxRef);
        final data = trxSnap.data();
        if (data == null || data['status'] == 'canceled') {
          throw StateError('Transaksi tidak dapat dibatalkan.');
        }
        final rawItems = data['items'] is List
            ? data['items'] as List
            : const [];
        final deltas = _sumOldItemQuantities(rawItems);
        final currentStocks = <String, int>{};
        for (final id in deltas.keys) {
          final snap = await txn.get(store.collection('products').doc(id));
          if (snap.exists && snap.data() != null) {
            currentStocks[id] = _asInt(snap.data()!['stock']);
          }
        }
        final trxCode = data['code'] as String? ?? transactionId;
        for (final entry in deltas.entries) {
          final before = currentStocks[entry.key];
          if (before == null) continue;
          final next = before + entry.value;
          txn.update(store.collection('products').doc(entry.key), {
            'stock': next,
            'updated_at': now,
          });
          txn.set(store.collection('stock_logs').doc(), {
            'product_id': entry.key,
            'transaction_id': transactionId,
            'type': 'sale_cancel',
            'quantity_change': entry.value,
            'stock_after': next,
            'reason': 'Pembatalan $trxCode',
            'created_at': now,
          });
        }
        txn.update(trxRef, {'status': 'canceled', 'canceled_at': now});
        txn.delete(saleMutationRef);
      });
    } catch (error) {
      if (_isOfflineError(error)) {
        await executeWithBatch();
        return;
      }
      rethrow;
    }
  }

  Future<void> saveCartDraft(List<CartLine> items) async {
    for (final item in items) {
      _validateLine(item);
    }
    final ref = await _cartDraftDoc();
    if (items.isEmpty) {
      await ref.delete();
      return;
    }
    await ref.set({
      'items': [for (final item in items) item.toMap()],
      'updated_at': _now(),
    });
  }

  Future<List<CartLine>> readCartDraft() async {
    final doc = await (await _cartDraftDoc()).get();
    final data = doc.data();
    if (data == null || data['items'] is! List) return const [];
    return [
      for (final raw in data['items'] as List)
        if (raw is Map)
          CartLine.fromMap(raw.map((k, v) => MapEntry(k.toString(), v))),
    ];
  }

  Future<void> clearCartDraft() async => (await _cartDraftDoc()).delete();

  List<Map<String, Object?>> _buildItemSnapshots(
    List<CartLine> items,
    String transactionId,
  ) => [
    for (final item in items)
      {
        'transaction_id': transactionId,
        'product_id': item.productId,
        'product_name': item.productName,
        'quantity': item.quantity,
        'unit_price': item.unitPrice,
        'unit_cost': item.unitCost,
        'subtotal': item.subtotal,
        'cost_price_missing': item.costPriceMissing,
      },
  ];

  Set<String> _collectProductIds(Object? oldItemsRaw, List<CartLine> items) {
    final ids = <String>{};
    if (oldItemsRaw is List) {
      for (final raw in oldItemsRaw) {
        if (raw is Map) {
          final id = raw['product_id']?.toString();
          if (id != null && id.isNotEmpty) ids.add(id);
        }
      }
    }
    for (final item in items) {
      final id = item.productId;
      if (id != null && id.isNotEmpty) ids.add(id);
    }
    return ids;
  }

  Map<String, int> _sumOldItemQuantities(List<dynamic> rawItems) {
    final deltas = <String, int>{};
    for (final raw in rawItems) {
      if (raw is Map) {
        final id = raw['product_id']?.toString();
        if (id != null && id.isNotEmpty) {
          deltas[id] = (deltas[id] ?? 0) + _asInt(raw['quantity']);
        }
      }
    }
    return deltas;
  }

  void _validateLine(CartLine item) {
    if (item.quantity <= 0 || item.unitPrice < 0 || item.unitCost < 0) {
      throw ArgumentError('Jumlah dan harga harus valid.');
    }
  }

  int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  int? _asNullableInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }
}
