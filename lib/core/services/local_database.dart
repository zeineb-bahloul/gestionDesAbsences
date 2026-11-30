import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

/// Opération en attente d'envoi au serveur (file hors ligne).
class PendingOperation {
  const PendingOperation({
    required this.id,
    required this.userId,
    required this.type,
    required this.payload,
    required this.status,
    required this.createdAt,
    this.error,
    this.updatedAt,
  });

  /// Identifiant unique, aussi envoyé comme client_id au serveur.
  final String id;
  final String userId;
  final String type;
  final Map<String, dynamic> payload;

  /// pending, conflict ou failed.
  final String status;
  final String? error;
  final DateTime createdAt;
  final DateTime? updatedAt;

  PendingOperation copyWith({String? status, String? error}) {
    return PendingOperation(
      id: id,
      userId: userId,
      type: type,
      payload: payload,
      status: status ?? this.status,
      error: error,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  Map<String, Object?> toRow() => {
    'id': id,
    'user_id': userId,
    'type': type,
    'payload': jsonEncode(payload),
    'status': status,
    'error': error,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': (updatedAt ?? createdAt).millisecondsSinceEpoch,
  };

  factory PendingOperation.fromRow(Map<String, Object?> row) {
    final decoded = jsonDecode(row['payload'] as String? ?? '{}');
    return PendingOperation(
      id: row['id'] as String,
      userId: row['user_id'] as String? ?? '',
      type: row['type'] as String,
      payload: decoded is Map<String, dynamic> ? decoded : {},
      status: row['status'] as String? ?? 'pending',
      error: row['error'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (row['created_at'] as num?)?.toInt() ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (row['updated_at'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}

class CachedValue {
  const CachedValue(this.data, this.savedAt);

  final Object? data;
  final DateTime savedAt;
}

/// Base SQLite locale : un cache de lecture, une file d'opérations et l'état
/// de synchro. Si SQLite n'est pas disponible (web, desktop sans FFI), les
/// données restent en mémoire pour la durée de la session.
class LocalDatabase {
  Database? _db;
  final Map<String, CachedValue> _memoryCache = {};
  final Map<String, PendingOperation> _memoryOps = {};
  final Map<String, String> _memoryState = {};

  bool get persistent => _db != null;

  Future<void> open() async {
    if (kIsWeb) return;
    try {
      final directory = await getDatabasesPath();
      _db = await openDatabase(
        '$directory/assiduite_offline.db',
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            create table read_cache (
              key text primary key,
              data text not null,
              saved_at integer not null
            )
          ''');
          await db.execute('''
            create table pending_operations (
              id text primary key,
              user_id text not null,
              type text not null,
              payload text not null,
              status text not null,
              error text,
              created_at integer not null,
              updated_at integer not null
            )
          ''');
          await db.execute('''
            create table sync_state (
              key text primary key,
              value text not null
            )
          ''');
        },
      );
    } catch (error) {
      debugPrint('SQLite indisponible, cache en mémoire : $error');
      _db = null;
    }
  }

  // --- Cache de lecture -----------------------------------------------------

  Future<void> putCache(String key, Object? data) async {
    final now = DateTime.now();
    _memoryCache[key] = CachedValue(data, now);
    final db = _db;
    if (db == null) return;
    try {
      await db.insert('read_cache', {
        'key': key,
        'data': jsonEncode(data),
        'saved_at': now.millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (error) {
      debugPrint('Cache non écrit ($key) : $error');
    }
  }

  Future<CachedValue?> readCache(String key) async {
    final db = _db;
    if (db == null) return _memoryCache[key];
    try {
      final rows = await db.query(
        'read_cache',
        where: 'key = ?',
        whereArgs: [key],
        limit: 1,
      );
      if (rows.isEmpty) return _memoryCache[key];
      final row = rows.first;
      return CachedValue(
        jsonDecode(row['data'] as String),
        DateTime.fromMillisecondsSinceEpoch((row['saved_at'] as num).toInt()),
      );
    } catch (error) {
      debugPrint('Cache illisible ($key) : $error');
      return _memoryCache[key];
    }
  }

  // --- File d'opérations ----------------------------------------------------

  Future<List<PendingOperation>> listOperations() async {
    final db = _db;
    if (db == null) {
      return _memoryOps.values.toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    final rows = await db.query('pending_operations', orderBy: 'created_at');
    return [for (final row in rows) PendingOperation.fromRow(row)];
  }

  Future<void> saveOperation(PendingOperation operation) async {
    _memoryOps[operation.id] = operation;
    final db = _db;
    if (db == null) return;
    await db.insert(
      'pending_operations',
      operation.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteOperation(String id) async {
    _memoryOps.remove(id);
    final db = _db;
    if (db == null) return;
    await db.delete('pending_operations', where: 'id = ?', whereArgs: [id]);
  }

  // --- État de synchro ------------------------------------------------------

  Future<void> setState(String key, String value) async {
    _memoryState[key] = value;
    final db = _db;
    if (db == null) return;
    await db.insert('sync_state', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getState(String key) async {
    final db = _db;
    if (db == null) return _memoryState[key];
    final rows = await db.query(
      'sync_state',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }
}
