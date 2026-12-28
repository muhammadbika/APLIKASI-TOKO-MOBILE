class DefaultCatalogItem {
  const DefaultCatalogItem({
    required this.name,
    required this.category,
    required this.unit,
    required this.sellPrice,
    required this.costPrice,
    required this.imageAssetPath,
    this.stock = 20,
    this.minStock = 5,
  });

  final String name;
  final String category;
  final String unit;
  final int sellPrice;
  final int costPrice;
  final String imageAssetPath;
  final int stock;
  final int minStock;

  Map<String, Object?> toMap(String now) => {
    'name': name,
    'category': category,
    'unit': unit,
    'sell_price': sellPrice,
    'cost_price': costPrice,
    'stock': stock,
    'min_stock': minStock,
    'imageBase64': null,
    'imageAssetPath': imageAssetPath,
    'is_archived': false,
    'created_at': now,
    'updated_at': now,
  };
}

const defaultCatalog = <DefaultCatalogItem>[
  DefaultCatalogItem(
    name: 'Beras',
    category: 'Sembako',
    unit: 'kg',
    sellPrice: 15000,
    costPrice: 13000,
    imageAssetPath: 'assets/images/products/beras.jpg',
  ),
  DefaultCatalogItem(
    name: 'Minyak Goreng',
    category: 'Sembako',
    unit: 'btl',
    sellPrice: 18000,
    costPrice: 16000,
    imageAssetPath: 'assets/images/products/minyak.jpg',
  ),
  DefaultCatalogItem(
    name: 'Gula Pasir',
    category: 'Sembako',
    unit: 'kg',
    sellPrice: 18000,
    costPrice: 16000,
    imageAssetPath: 'assets/images/products/gula.jpg',
  ),
  DefaultCatalogItem(
    name: 'Telur Ayam',
    category: 'Sembako',
    unit: 'kg',
    sellPrice: 30000,
    costPrice: 27000,
    imageAssetPath: 'assets/images/products/telur.jpg',
  ),
  DefaultCatalogItem(
    name: 'Tepung Terigu',
    category: 'Sembako',
    unit: 'kg',
    sellPrice: 14000,
    costPrice: 12000,
    imageAssetPath: 'assets/images/products/tepung.jpg',
  ),
  DefaultCatalogItem(
    name: 'Mie Instan',
    category: 'Sembako',
    unit: 'pcs',
    sellPrice: 3500,
    costPrice: 2800,
    imageAssetPath: 'assets/images/products/mie_instan.jpg',
  ),
  DefaultCatalogItem(
    name: 'Kopi',
    category: 'Minuman',
    unit: 'bks',
    sellPrice: 2000,
    costPrice: 1400,
    imageAssetPath: 'assets/images/products/kopi.jpg',
  ),
  DefaultCatalogItem(
    name: 'Teh',
    category: 'Minuman',
    unit: 'bks',
    sellPrice: 5000,
    costPrice: 3500,
    imageAssetPath: 'assets/images/products/teh.jpg',
  ),
  DefaultCatalogItem(
    name: 'Air Mineral',
    category: 'Minuman',
    unit: 'btl',
    sellPrice: 4000,
    costPrice: 2500,
    imageAssetPath: 'assets/images/products/air_mineral.jpg',
  ),
  DefaultCatalogItem(
    name: 'Susu',
    category: 'Minuman',
    unit: 'pcs',
    sellPrice: 5000,
    costPrice: 3800,
    imageAssetPath: 'assets/images/products/susu.jpg',
  ),
  DefaultCatalogItem(
    name: 'Keripik',
    category: 'Jajanan',
    unit: 'bks',
    sellPrice: 5000,
    costPrice: 3500,
    imageAssetPath: 'assets/images/products/keripik.jpg',
  ),
  DefaultCatalogItem(
    name: 'Biskuit',
    category: 'Jajanan',
    unit: 'bks',
    sellPrice: 8000,
    costPrice: 6000,
    imageAssetPath: 'assets/images/products/biskuit.jpg',
  ),
];

final defaultCatalogImageByName = {
  for (final item in defaultCatalog)
    item.name.toLowerCase(): item.imageAssetPath,
};
