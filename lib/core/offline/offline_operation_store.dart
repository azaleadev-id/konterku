import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class OfflineOperationStore {
  OfflineOperationStore._();

  static final OfflineOperationStore instance = OfflineOperationStore._();
  Database? _database;

  Future<Database> get _db async {
    final existing = _database;
    if (existing != null) return existing;
    final path = p.join(await getDatabasesPath(), 'konterku_offline.db');
    return _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE offline_operations (
            id TEXT PRIMARY KEY,
            owner_user_id TEXT NOT NULL,
            method TEXT NOT NULL,
            path TEXT NOT NULL,
            payload TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX offline_operations_owner_created '
          'ON offline_operations(owner_user_id, created_at)',
        );
      },
    );
  }

  Future<void> enqueue({
    required String id,
    required String ownerUserId,
    required String method,
    required String path,
    required Map<String, dynamic> payload,
  }) async {
    final db = await _db;
    await db.insert('offline_operations', {
      'id': id,
      'owner_user_id': ownerUserId,
      'method': method,
      'path': path,
      'payload': jsonEncode(payload),
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<int> count(String ownerUserId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM offline_operations WHERE owner_user_id = ?',
      [ownerUserId],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<List<OfflineOperation>> pending(String ownerUserId) async {
    final db = await _db;
    final rows = await db.query(
      'offline_operations',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
      orderBy: 'created_at ASC',
    );
    return rows.map(OfflineOperation.fromRow).toList();
  }

  Future<void> remove(String id) async {
    final db = await _db;
    await db.delete('offline_operations', where: 'id = ?', whereArgs: [id]);
  }
}

class OfflineOperation {
  const OfflineOperation({
    required this.id,
    required this.method,
    required this.path,
    required this.payload,
  });

  final String id;
  final String method;
  final String path;
  final Map<String, dynamic> payload;

  factory OfflineOperation.fromRow(Map<String, Object?> row) =>
      OfflineOperation(
        id: row['id']! as String,
        method: row['method']! as String,
        path: row['path']! as String,
        payload: jsonDecode(row['payload']! as String) as Map<String, dynamic>,
      );
}
