import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  Database? _database;
  Future<Database> get database async => _database ??= await _open();

  Future<Database> _open() async => openDatabase(
    p.join(await getDatabasesPath(), 'toko_andien.db'),
    version: 1,
    onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    },
    onCreate: (db, version) async {
      await db.execute(
        '''CREATE TABLE products (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, sku TEXT UNIQUE, price INTEGER NOT NULL DEFAULT 0, cost_price INTEGER NOT NULL DEFAULT 0, stock INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
      );
      await db.execute(
        '''CREATE TABLE transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT NOT NULL UNIQUE, total INTEGER NOT NULL, status TEXT NOT NULL DEFAULT 'completed', created_at TEXT NOT NULL, edited_at TEXT)''',
      );
      await db.execute(
        '''CREATE TABLE transaction_items (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE CASCADE, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, product_name TEXT NOT NULL, quantity INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL, subtotal INTEGER NOT NULL)''',
      );
      await db.execute(
        '''CREATE TABLE cash_mutations (id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER REFERENCES transactions(id) ON DELETE CASCADE, kind TEXT NOT NULL, amount INTEGER NOT NULL, description TEXT NOT NULL, created_at TEXT NOT NULL)''',
      );
      await db.execute(
        '''CREATE TABLE stock_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, transaction_id INTEGER REFERENCES transactions(id) ON DELETE SET NULL, type TEXT NOT NULL, quantity_change INTEGER NOT NULL, reason TEXT NOT NULL, created_at TEXT NOT NULL)''',
      );
      await db.execute(
        '''CREATE TABLE settings (id INTEGER PRIMARY KEY CHECK (id = 1), record_stock_expense INTEGER NOT NULL DEFAULT 0)''',
      );
      await db.insert('settings', {'id': 1, 'record_stock_expense': 0});
      await db.execute(
        '''CREATE TABLE cart_draft (id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER REFERENCES products(id) ON DELETE SET NULL, product_name TEXT NOT NULL, quantity INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''',
      );
    },
  );
}
