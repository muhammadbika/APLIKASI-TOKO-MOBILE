bool _readBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return fallback;
}

int _readInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return fallback;
}

int? _readNullableInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

class Product {
  const Product({
    this.id,
    required this.name,
    this.sku,
    this.barcode,
    this.category = 'Umum',
    this.unit = 'pcs',
    required this.price,
    this.costPrice,
    required this.stock,
    this.minStock = 5,
    this.imageBase64,
    this.imageAssetPath,
    this.isArchived = false,
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String name;
  final String? sku;
  final String? barcode;
  final String? imageBase64;
  final String? imageAssetPath;
  final String category;
  final String unit;
  final int price;
  final int stock;
  final int minStock;
  final int? costPrice;
  final bool isArchived;
  final String? createdAt;
  final String? updatedAt;

  Map<String, Object?> toMap() => {
    'name': name,
    'sku': sku,
    'barcode': barcode,
    'category': category,
    'unit': unit,
    'sell_price': price,
    'cost_price': costPrice,
    'stock': stock,
    'min_stock': minStock,
    'imageBase64': imageBase64,
    'imageAssetPath': imageAssetPath,
    'is_archived': isArchived,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory Product.fromMap(Map<String, Object?> m, {String? id}) => Product(
    id: id ?? m['id']?.toString(),
    name: m['name'] as String? ?? '',
    sku: m['sku'] as String?,
    barcode: m['barcode'] as String?,
    category: m['category'] as String? ?? 'Umum',
    unit: m['unit'] as String? ?? 'pcs',
    price: _readInt(m['sell_price'] ?? m['price']),
    costPrice: _readNullableInt(m['cost_price']),
    stock: _readInt(m['stock']),
    minStock: _readInt(m['min_stock'], fallback: 5),
    imageBase64: m['imageBase64'] is String ? m['imageBase64'] as String : null,
    imageAssetPath: m['imageAssetPath'] is String
        ? m['imageAssetPath'] as String
        : null,
    isArchived: _readBool(m['is_archived']),
    createdAt: m['created_at'] as String?,
    updatedAt: m['updated_at'] as String?,
  );
}

class CartLine {
  const CartLine({
    this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.unitCost,
    this.costPriceMissing = false,
  });

  final String? productId;
  final String productName;
  final int quantity;
  final int unitPrice;
  final int unitCost;
  final bool costPriceMissing;

  int get subtotal => quantity * unitPrice;
  int get costSubtotal => quantity * unitCost;

  Map<String, Object?> toMap() => {
    'product_id': productId,
    'product_name': productName,
    'quantity': quantity,
    'unit_price': unitPrice,
    'unit_cost': unitCost,
    'cost_price_missing': costPriceMissing,
  };

  factory CartLine.fromMap(Map<String, Object?> m) => CartLine(
    productId: m['product_id']?.toString(),
    productName: m['product_name'] as String? ?? '',
    quantity: _readInt(m['quantity']),
    unitPrice: _readInt(m['unit_price']),
    unitCost: _readInt(m['unit_cost']),
    costPriceMissing: _readBool(m['cost_price_missing']),
  );
}

class SaleTransaction {
  const SaleTransaction({
    this.id,
    required this.code,
    required this.total,
    this.paymentMethod = 'tunai',
    this.amountReceived = 0,
    this.changeAmount = 0,
    required this.status,
    required this.createdAt,
    this.editedAt,
    this.canceledAt,
    this.items = const [],
  });

  final String? id;
  final int total;
  final int amountReceived;
  final int changeAmount;
  final String code;
  final String paymentMethod;
  final String status;
  final String createdAt;
  final String? editedAt;
  final String? canceledAt;
  final List<TransactionItem> items;

  Map<String, Object?> toMap() => {
    'code': code,
    'total': total,
    'payment_method': paymentMethod,
    'amount_received': amountReceived,
    'change_amount': changeAmount,
    'status': status,
    'created_at': createdAt,
    'edited_at': editedAt,
    'canceled_at': canceledAt,
    'items': [for (final item in items) item.toMap()],
  };

  factory SaleTransaction.fromMap(Map<String, Object?> m, {String? id}) {
    final docId = id ?? m['id']?.toString();
    final rawItems = m['items'];
    final parsedItems = rawItems is List
        ? [
            for (final entry in rawItems)
              if (entry is Map)
                TransactionItem.fromMap(
                  entry.map((k, v) => MapEntry(k.toString(), v)),
                  transactionId: docId ?? '',
                ),
          ]
        : const <TransactionItem>[];
    return SaleTransaction(
      id: docId,
      code: m['code'] as String? ?? '',
      total: _readInt(m['total']),
      paymentMethod: m['payment_method'] as String? ?? 'tunai',
      amountReceived: _readInt(m['amount_received']),
      changeAmount: _readInt(m['change_amount']),
      status: m['status'] as String? ?? 'completed',
      createdAt: m['created_at'] as String? ?? '',
      editedAt: m['edited_at'] as String?,
      canceledAt: m['canceled_at'] as String?,
      items: parsedItems,
    );
  }
}

class TransactionItem {
  const TransactionItem({
    this.id,
    required this.transactionId,
    this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.unitCost,
    this.costPriceMissing = false,
  });

  final String? id;
  final String transactionId;
  final String? productId;
  final String productName;
  final int quantity;
  final int unitPrice;
  final int unitCost;
  final bool costPriceMissing;

  int get subtotal => quantity * unitPrice;

  Map<String, Object?> toMap() => {
    'transaction_id': transactionId,
    'product_id': productId,
    'product_name': productName,
    'quantity': quantity,
    'unit_price': unitPrice,
    'unit_cost': unitCost,
    'subtotal': subtotal,
    'cost_price_missing': costPriceMissing,
  };

  factory TransactionItem.fromMap(
    Map<String, Object?> m, {
    String? id,
    String? transactionId,
  }) => TransactionItem(
    id: id ?? m['id']?.toString(),
    transactionId: transactionId ?? m['transaction_id']?.toString() ?? '',
    productId: m['product_id']?.toString(),
    productName: m['product_name'] as String? ?? '',
    quantity: _readInt(m['quantity']),
    unitPrice: _readInt(m['unit_price']),
    unitCost: _readInt(m['unit_cost']),
    costPriceMissing: _readBool(m['cost_price_missing']),
  );
}

class AppSettings {
  const AppSettings({
    this.storeName = 'Toko Andien',
    this.storeAddress = '',
    this.storePhone = '',
    this.receiptNote = 'Terima kasih sudah berbelanja!',
    this.openingCash = 0,
    this.defaultMinStock = 5,
    this.zeroStockRule = 'blokir',
    this.barcodeEnabled = false,
    this.printerEnabled = false,
    this.recordStockExpense = true,
    this.trxSeq = 0,
    this.lastBackupAt,
  });

  final String storeName;
  final String storeAddress;
  final String storePhone;
  final String receiptNote;
  final int openingCash;
  final int defaultMinStock;
  final String zeroStockRule;
  final bool barcodeEnabled;
  final bool printerEnabled;
  final bool recordStockExpense;
  final int trxSeq;
  final String? lastBackupAt;

  bool get asksOnZeroStock => zeroStockRule == 'tanya';

  Map<String, Object?> toMap() => {
    'store_name': storeName,
    'store_address': storeAddress,
    'store_phone': storePhone,
    'receipt_note': receiptNote,
    'opening_cash': openingCash,
    'default_min_stock': defaultMinStock,
    'zero_stock_rule': zeroStockRule,
    'barcode_enabled': barcodeEnabled,
    'printer_enabled': printerEnabled,
    'record_stock_expense': recordStockExpense,
    'trx_seq': trxSeq,
    'last_backup_at': lastBackupAt,
  };

  factory AppSettings.fromMap(Map<String, Object?> m) => AppSettings(
    storeName: m['store_name'] as String? ?? 'Toko Andien',
    storeAddress: m['store_address'] as String? ?? '',
    storePhone: m['store_phone'] as String? ?? '',
    receiptNote:
        m['receipt_note'] as String? ?? 'Terima kasih sudah berbelanja!',
    openingCash: _readInt(m['opening_cash']),
    defaultMinStock: _readInt(m['default_min_stock'], fallback: 5),
    zeroStockRule: m['zero_stock_rule'] as String? ?? 'blokir',
    barcodeEnabled: _readBool(m['barcode_enabled']),
    printerEnabled: _readBool(m['printer_enabled']),
    recordStockExpense: _readBool(m['record_stock_expense'], fallback: true),
    trxSeq: _readInt(m['trx_seq']),
    lastBackupAt: m['last_backup_at'] as String?,
  );
}

class CheckoutResult {
  const CheckoutResult({
    required this.transactionId,
    required this.trxCode,
    required this.paymentMethod,
    required this.totalAmount,
    required this.amountReceived,
    required this.changeAmount,
    required this.createdAt,
    required this.items,
    required this.settings,
    this.hasNegativeStockWarning = false,
  });

  final String transactionId;
  final String trxCode;
  final String paymentMethod;
  final int totalAmount;
  final int amountReceived;
  final int changeAmount;
  final String createdAt;
  final List<CartLine> items;
  final AppSettings settings;
  final bool hasNegativeStockWarning;
}

class CashMutation {
  const CashMutation({
    this.id,
    this.transactionId,
    this.stockLogId,
    required this.type,
    required this.kind,
    required this.amount,
    required this.description,
    this.sourceFund = 'kas_warung',
    required this.createdAt,
  });

  final String? id;
  final String? transactionId;
  final String? stockLogId;
  final String type;
  final String kind;
  final int amount;
  final String description;
  final String sourceFund;
  final String createdAt;

  bool get isIncome => amount >= 0;
  bool get affectsCashBalance => sourceFund != 'uang_pribadi';

  Map<String, Object?> toMap() => {
    'transaction_id': transactionId,
    'stock_log_id': stockLogId,
    'type': type,
    'kind': kind,
    'amount': amount,
    'description': description,
    'source_fund': sourceFund,
    'created_at': createdAt,
  };

  factory CashMutation.fromMap(Map<String, Object?> m, {String? id}) {
    final amount = _readInt(m['amount']);
    return CashMutation(
      id: id ?? m['id']?.toString(),
      transactionId: m['transaction_id']?.toString(),
      stockLogId: m['stock_log_id']?.toString(),
      type: m['type'] as String? ?? (amount >= 0 ? 'in' : 'out'),
      kind: m['kind'] as String? ?? (amount >= 0 ? 'manual_in' : 'operational'),
      amount: amount,
      description: m['description'] as String? ?? '',
      sourceFund: m['source_fund'] as String? ?? 'kas_warung',
      createdAt: m['created_at'] as String? ?? '',
    );
  }
}
