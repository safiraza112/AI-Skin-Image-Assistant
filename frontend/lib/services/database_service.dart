import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/scan_record.dart';
import 'image_service.dart';
import 'settings_service.dart';

/// Local SQLite persistence for scan history (sqflite).
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  static const String _dbName = 'skin_assistant.db';
  static const String _table = 'scans';

  Future<Database>? _dbFuture;

  Future<Database> get _database async {
    try {
      return await (_dbFuture ??= _open());
    } catch (e) {
      // If opening fails, allow a retry next time.
      _dbFuture = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    return openDatabase(
      p.join(dir, _dbName),
      version: 2,
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          await db.execute('ALTER TABLE $_table ADD COLUMN user_id INTEGER NOT NULL DEFAULT 0');
          await _createUsers(db);
        }
      },
      onCreate: (db, version) async {
        await _createUsers(db);
        await db.execute('''
          CREATE TABLE $_table (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at TEXT NOT NULL,
            condition_id TEXT NOT NULL,
            condition_name TEXT NOT NULL,
            confidence REAL NOT NULL,
            urgency_level TEXT NOT NULL,
            body_area TEXT,
            duration TEXT,
            symptoms TEXT,
            image_path TEXT,
            result_json TEXT NOT NULL,
            user_id INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('CREATE INDEX idx_scans_created ON $_table (created_at DESC)');
      },
    );
  }

  static Future<void> _createUsers(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        salt TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<int> insertUser(Map<String, Object?> values) async {
    final db = await _database;
    return db.insert('users', values, conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<Map<String, Object?>?> findUserByEmail(String email) async {
    final db = await _database;
    final rows = await db.query('users', where: 'email = ?', whereArgs: [email], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> insertScan(ScanRecord record) async {
    final db = await _database;
    final map = record.toMap()..remove('id');
    map['user_id'] = SettingsService.userId;
    return db.insert(_table, map, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<ScanRecord>> getAllScans() async {
    final db = await _database;
    final rows = await db.query(_table, where: 'user_id = ?', whereArgs: [SettingsService.userId], orderBy: 'id DESC');
    final out = <ScanRecord>[];
    for (final row in rows) {
      try {
        out.add(ScanRecord.fromMap(row));
      } catch (e) {
        debugPrint('Skipping corrupted history row: $e');
      }
    }
    return out;
  }

  Future<ScanRecord?> getLatestScan() async {
    final db = await _database;
    final rows = await db.query(_table, where: 'user_id = ?', whereArgs: [SettingsService.userId], orderBy: 'id DESC', limit: 1);
    if (rows.isEmpty) return null;
    return ScanRecord.fromMap(rows.first);
  }

  Future<int> countScans() async {
    final db = await _database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM $_table WHERE user_id = ?', [SettingsService.userId]);
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> deleteScan(ScanRecord record) async {
    if (record.id == null) return;
    final db = await _database;
    await db.delete(_table, where: 'id = ?', whereArgs: [record.id]);
    await ImageService.deleteQuietly(record.imagePath);
  }

  Future<void> clearAll() async {
    final db = await _database;
    await db.delete(_table, where: 'user_id = ?', whereArgs: [SettingsService.userId]);
    await ImageService.deleteAllScanImages();
  }
}
