import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  Database? _database;
  Future<Database> get database async => _database ??= await _open();

  Future<Database> _open() async => openDatabase(
    p.join(await getDatabasesPath(), 'toko_andien.db'),
    version: 3,
    onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, version) async {
      await _createProducts(db);
      await db.execute(
        '''CREATE TABLE transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL UNIQUE, total INTEGER NOT NULL, status TEXT NOT NULL DEFAULT 'completed', created_at TEXT NOT NULL, edited_at TEXT)''',
      );
      await db.execute(
        '''CREATE TABLE transaction_items (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE CASCADE, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, product_name TEXT NOT NULL, quantity INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL, subtotal INTEGER NOT NULL)''',
      );
      await db.execute(
        '''CREATE TABLE cash_mutations (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER REFERENCES transactions(id) ON DELETE CASCADE, kind TEXT NOT NULL, amount INTEGER NOT NULL, description TEXT NOT NULL, source_fund TEXT NOT NULL DEFAULT 'kas_warung', created_at TEXT NOT NULL)''',
      );
      await db.execute(
        '''CREATE TABLE stock_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, transaction_id INTEGER REFERENCES transactions(id) ON DELETE SET NULL, type TEXT NOT NULL, quantity_change INTEGER NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL)''',
      );
      await db.execute(
        '''CREATE TABLE settings (id INTEGER PRIMARY KEY CHECK (id = 1), record_stock_expense INTEGER NOT NULL DEFAULT 1)''',
      );
      await db.insert('settings', {'id': 1, 'record_stock_expense': 1});
      await db.execute(
        '''CREATE TABLE cart_draft (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, product_name TEXT NOT NULL, quantity INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''',
      );
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 3) {
        await _rebuildProducts(db, hasStage2Columns: oldVersion >= 2);
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE cash_mutations ADD COLUMN source_fund TEXT',
          );
          await db.update('settings', {
            'record_stock_expense': 1,
          }, where: 'id = 1');
        }
        await db.update('cash_mutations', {
          'source_fund': 'kas_warung',
        }, where: 'source_fund IS NULL');
      }
    },
  );

  Future<void> _createProducts(DatabaseExecutor db) async => db.execute(
    '''CREATE TABLE products (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL, unit TEXT NOT NULL DEFAULT 'pcs', sell_price INTEGER NOT NULL, cost_price INTEGER, stock INTEGER NOT NULL DEFAULT 0, min_stock INTEGER NOT NULL DEFAULT 5, barcode TEXT, image_path TEXT, is_archived INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, sku TEXT UNIQUE)''',
  );

  Future<void> _rebuildProducts(
    DatabaseExecutor db, {
    required bool hasStage2Columns,
  }) async {
    // Preserve product-linked rows while rebuilding products with nullable cost_price.
    await db.execute(
      'CREATE TABLE transaction_items_backup AS SELECT * FROM transaction_items',
    );
    await db.execute(
      'CREATE TABLE stock_logs_backup AS SELECT * FROM stock_logs',
    );
    await db.execute(
      'CREATE TABLE cart_draft_backup AS SELECT * FROM cart_draft',
    );
    await db.execute('DROP TABLE transaction_items');
    await db.execute('DROP TABLE stock_logs');
    await db.execute('DROP TABLE cart_draft');
    await _createProductsNamed(db, 'products_v3');
    if (hasStage2Columns) {
      await db.execute(
        'INSERT INTO products_v3 (id, name, category, unit, sell_price, cost_price, stock, min_stock, barcode, image_path, is_archived, created_at, updated_at, sku) SELECT id, name, category, unit, price, cost_price, stock, min_stock, barcode, image_path, is_archived, created_at, updated_at, sku FROM products',
      );
    } else {
      await db.execute(
        'INSERT INTO products_v3 (id, name, category, unit, sell_price, cost_price, stock, created_at, updated_at, sku) SELECT id, name, \'Umum\', \'pcs\', price, cost_price, stock, created_at, updated_at, sku FROM products',
      );
    }
    await db.execute('DROP TABLE products');
    await db.execute('ALTER TABLE products_v3 RENAME TO products');
    await db.execute(
      '''CREATE TABLE transaction_items (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE CASCADE, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, product_name TEXT NOT NULL, quantity INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL, subtotal INTEGER NOT NULL)''',
    );
    await db.execute(
      '''CREATE TABLE stock_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, transaction_id INTEGER REFERENCES transactions(id) ON DELETE SET NULL, type TEXT NOT NULL, quantity_change INTEGER NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL)''',
    );
    await db.execute(
      '''CREATE TABLE cart_draft (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, product_name TEXT NOT NULL, quantity INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''',
    );
    await db.execute(
      'INSERT INTO transaction_items SELECT * FROM transaction_items_backup',
    );
    await db.execute('INSERT INTO stock_logs SELECT * FROM stock_logs_backup');
    await db.execute('INSERT INTO cart_draft SELECT * FROM cart_draft_backup');
    await db.execute('DROP TABLE transaction_items_backup');
    await db.execute('DROP TABLE stock_logs_backup');
    await db.execute('DROP TABLE cart_draft_backup');
  }

  Future<void> _createProductsNamed(
    DatabaseExecutor db,
    String table,
  ) async => db.execute(
    '''CREATE TABLE $table (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, category TEXT NOT NULL DEFAULT 'Umum', unit TEXT NOT NULL DEFAULT 'pcs', sell_price INTEGER NOT NULL DEFAULT 0, cost_price INTEGER, stock INTEGER NOT NULL DEFAULT 0, min_stock INTEGER NOT NULL DEFAULT 5, barcode TEXT, image_path TEXT, is_archived INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT NOT NULL, sku TEXT UNIQUE)''',
  );
}
