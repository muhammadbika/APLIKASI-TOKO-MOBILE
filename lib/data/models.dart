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
    this.imagePath,
    this.isArchived = false,
    this.createdAt,
    this.updatedAt,
  });
  final int? id;
  final String name;
  final String? sku;
  final String? barcode, imagePath;
  final String category, unit;
  final int price, stock, minStock;
  final int? costPrice;
  final bool isArchived;
  final String? createdAt, updatedAt;
  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'sku': sku,
    'barcode': barcode,
    'category': category,
    'unit': unit,
    'sell_price': price,
    'cost_price': costPrice,
    'stock': stock,
    'min_stock': minStock,
    'image_path': imagePath,
    'is_archived': isArchived ? 1 : 0,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
  factory Product.fromMap(Map<String, Object?> m) => Product(
    id: m['id'] as int?,
    name: m['name'] as String,
    sku: m['sku'] as String?,
    barcode: m['barcode'] as String?,
    category: m['category'] as String? ?? 'Umum',
    unit: m['unit'] as String? ?? 'pcs',
    price: m['sell_price'] as int,
    costPrice: m['cost_price'] as int?,
    stock: m['stock'] as int,
    minStock: m['min_stock'] as int? ?? 5,
    imagePath: m['image_path'] as String?,
    isArchived: (m['is_archived'] as int? ?? 0) == 1,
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
  });
  final int? productId;
  final String productName;
  final int quantity, unitPrice, unitCost;
  int get subtotal => quantity * unitPrice;
  int get costSubtotal => quantity * unitCost;
  Map<String, Object?> toMap() => {
    'product_id': productId,
    'product_name': productName,
    'quantity': quantity,
    'unit_price': unitPrice,
    'unit_cost': unitCost,
  };
  factory CartLine.fromMap(Map<String, Object?> m) => CartLine(
    productId: m['product_id'] as int?,
    productName: m['product_name'] as String,
    quantity: m['quantity'] as int,
    unitPrice: m['unit_price'] as int,
    unitCost: m['unit_cost'] as int,
  );
}

class SaleTransaction {
  const SaleTransaction({
    this.id,
    required this.code,
    required this.total,
    required this.status,
    required this.createdAt,
    this.editedAt,
  });
  final int? id, total;
  final String code, status, createdAt;
  final String? editedAt;
  Map<String, Object?> toMap() => {
    'id': id,
    'code': code,
    'total': total,
    'status': status,
    'created_at': createdAt,
    'edited_at': editedAt,
  };
  factory SaleTransaction.fromMap(Map<String, Object?> m) => SaleTransaction(
    id: m['id'] as int?,
    code: m['code'] as String,
    total: m['total'] as int,
    status: m['status'] as String,
    createdAt: m['created_at'] as String,
    editedAt: m['edited_at'] as String?,
  );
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
  });
  final int? id, transactionId, productId;
  final String productName;
  final int quantity, unitPrice, unitCost;
  int get subtotal => quantity * unitPrice;
  Map<String, Object?> toMap() => {
    'id': id,
    'transaction_id': transactionId,
    'product_id': productId,
    'product_name': productName,
    'quantity': quantity,
    'unit_price': unitPrice,
    'unit_cost': unitCost,
    'subtotal': subtotal,
  };
  factory TransactionItem.fromMap(Map<String, Object?> m) => TransactionItem(
    id: m['id'] as int?,
    transactionId: m['transaction_id'] as int,
    productId: m['product_id'] as int?,
    productName: m['product_name'] as String,
    quantity: m['quantity'] as int,
    unitPrice: m['unit_price'] as int,
    unitCost: m['unit_cost'] as int,
  );
}
