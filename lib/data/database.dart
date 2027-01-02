import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Thin wrapper around the on-device SQLite database.
class DatabaseService {
  Database? _db;

  Database get db {
    final value = _db;
    if (value == null) {
      throw StateError('Database has not been opened yet');
    }
    return value;
  }

  Future<void> open() async {
    if (_db != null) return;
    final dir = await getDatabasesPath();
    final path = p.join(dir, 'monee.db');
    _db = await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE accounts (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            icon TEXT NOT NULL,
            color INTEGER NOT NULL,
            currency TEXT NOT NULL,
            initialBalance REAL NOT NULL,
            sortOrder INTEGER NOT NULL,
            archived INTEGER NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE categories (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            color INTEGER NOT NULL,
            icon TEXT NOT NULL,
            isIncome INTEGER NOT NULL,
            parentId TEXT,
            sortOrder INTEGER NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            amount REAL NOT NULL,
            categoryId TEXT NOT NULL,
            accountId TEXT NOT NULL,
            note TEXT NOT NULL,
            date TEXT NOT NULL,
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL,
            isPaid INTEGER NOT NULL,
            type INTEGER NOT NULL,
            recurrence INTEGER NOT NULL,
            interval INTEGER NOT NULL,
            endDate TEXT,
            photoPath TEXT,
            goalId TEXT,
            goalContribution INTEGER NOT NULL,
            linkedId TEXT,
            excludeFromBudget INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE budgets (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            amount REAL NOT NULL,
            period INTEGER NOT NULL,
            startDate TEXT NOT NULL,
            endDate TEXT,
            categoryIds TEXT NOT NULL,
            categoryLimits TEXT NOT NULL DEFAULT '{}',
            accountId TEXT,
            color INTEGER NOT NULL,
            icon TEXT NOT NULL,
            pinned INTEGER NOT NULL,
            archived INTEGER NOT NULL,
            rollover INTEGER NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE goals (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            target REAL NOT NULL,
            type INTEGER NOT NULL,
            targetDate TEXT,
            color INTEGER NOT NULL,
            icon TEXT NOT NULL,
            note TEXT NOT NULL,
            pinned INTEGER NOT NULL,
            archived INTEGER NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE smart_titles (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            categoryId TEXT NOT NULL,
            exactMatch INTEGER NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE templates (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            title TEXT NOT NULL,
            amount REAL NOT NULL,
            categoryId TEXT NOT NULL,
            accountId TEXT NOT NULL,
            type INTEGER NOT NULL,
            note TEXT NOT NULL,
            icon TEXT NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE scanner_templates (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            contains TEXT NOT NULL,
            titleBefore TEXT NOT NULL,
            titleAfter TEXT NOT NULL,
            amountBefore TEXT NOT NULL,
            amountAfter TEXT NOT NULL,
            categoryId TEXT NOT NULL,
            createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE activity_log (
            id TEXT PRIMARY KEY,
            action TEXT NOT NULL,
            entity TEXT NOT NULL,
            entityId TEXT NOT NULL,
            message TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
        await db.execute(_createUpiAttemptsTable);
        await db.execute('CREATE INDEX idx_tx_date ON transactions(date)');
        await db.execute('CREATE INDEX idx_tx_account ON transactions(accountId)');
        await db.execute('CREATE INDEX idx_tx_category ON transactions(categoryId)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE transactions ADD COLUMN excludeFromBudget INTEGER NOT NULL DEFAULT 0');
        }
        if (oldVersion < 3) {
          await db.execute(_createUpiAttemptsTable);
        }
      },
    );
  }

  static const String _createUpiAttemptsTable = '''
    CREATE TABLE IF NOT EXISTS upi_attempts (
      txId TEXT PRIMARY KEY,
      uri TEXT NOT NULL,
      packageName TEXT,
      startedAt TEXT NOT NULL
    )
  ''';

  Future<List<Map<String, dynamic>>> selectAll(String table, {String? orderBy}) async {
    final rows = await db.query(table, orderBy: orderBy);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> upsert(String table, Map<String, Object?> values) async {
    await db.insert(table, values, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteById(String table, String id) async {
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteWhere(String table, String where, List<Object?> args) async {
    await db.delete(table, where: where, whereArgs: args);
  }

  Future<void> clearAll() async {
    const tables = [
      'accounts',
      'categories',
      'transactions',
      'budgets',
      'goals',
      'smart_titles',
      'templates',
      'scanner_templates',
      'activity_log',
      'upi_attempts',
    ];
    for (final table in tables) {
      await db.delete(table);
    }
  }

  Future<void> insertAll(String table, List<Map<String, Object?>> rows) async {
    final batch = db.batch();
    for (final row in rows) {
      batch.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
