import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as sqlcipher;

import '../crypto/keystore_service.dart';

class DatabaseService {
  final KeystoreService keystore;
  final String? pathOverride;
  Database? _db;

  DatabaseService({required this.keystore, this.pathOverride});

  bool get _isDesktop => Platform.isLinux || Platform.isWindows;

  Future<Database> get db async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = pathOverride ??
        p.join((await getApplicationDocumentsDirectory()).path, 'shadowchat.db');

    if (_isDesktop) {
      sqfliteFfiInit();
      final factory = databaseFactoryFfi;
      return factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 8,
          onCreate: (db, v) async => _createSchema(db),
          onUpgrade: (db, oldV, newV) async {
            if (oldV < 2) await _createSchema(db);
            if (oldV < 3) await _migrateToV3(db);
            if (oldV < 4) await _migrateToV4(db);
            if (oldV < 5) await _migrateToV5(db);
            if (oldV < 6) await _migrateToV6(db);
            if (oldV < 7) await _migrateToV7(db);
            if (oldV < 8) await _migrateToV8(db);
          },
        ),
      );
    }

    var pw = await keystore.read('db_password');
    if (pw == null) {
      final bytes = List<int>.generate(32, (i) => (i * 37 + 13) % 256);
      pw = base64Encode(bytes);
      await keystore.write('db_password', pw);
    }
    final database = await sqlcipher.openDatabase(
      path,
      password: pw,
      version: 8,
      onCreate: (db, v) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) await _createSchema(db);
        if (oldV < 3) await _migrateToV3(db);
        if (oldV < 4) await _migrateToV4(db);
        if (oldV < 5) await _migrateToV5(db);
        if (oldV < 6) await _migrateToV6(db);
        if (oldV < 7) await _migrateToV7(db);
        if (oldV < 8) await _migrateToV8(db);
      },
    );
    return database;
  }

  Future<void> _migrateToV3(Database db) async {
    try {
      await db.execute('ALTER TABLE conversations ADD COLUMN group_id TEXT');
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE conversations ADD COLUMN is_group INTEGER DEFAULT 0');
    } catch (_) {}
    await db.execute('''
      CREATE TABLE IF NOT EXISTS groups (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_members (
        group_id TEXT NOT NULL,
        contact_id TEXT NOT NULL,
        added_at INTEGER NOT NULL,
        PRIMARY KEY (group_id, contact_id)
      )
    ''');
  }

  Future<void> _migrateToV4(Database db) async {
    try {
      await db.execute('ALTER TABLE messages ADD COLUMN reply_to_id TEXT');
    } catch (_) {}
    try {
      await db.execute('ALTER TABLE messages ADD COLUMN forwarded_from TEXT');
    } catch (_) {}
    try {
      await db.execute('ALTER TABLE messages ADD COLUMN expires_at INTEGER');
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE conversations ADD COLUMN restrict_saving INTEGER DEFAULT 0');
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE conversations ADD COLUMN ttl_seconds INTEGER DEFAULT 0');
    } catch (_) {}
  }

  Future<void> _migrateToV5(Database db) async {
    try {
      await db.execute(
          'ALTER TABLE conversations ADD COLUMN is_muted INTEGER DEFAULT 0');
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE conversations ADD COLUMN is_archived INTEGER DEFAULT 0');
    } catch (_) {}
  }

  Future<void> _migrateToV6(Database db) async {
    try {
      await db.execute('ALTER TABLE messages ADD COLUMN edited_at INTEGER');
    } catch (_) {}
    try {
      await db.execute('ALTER TABLE messages ADD COLUMN reactions TEXT');
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE messages ADD COLUMN is_pinned INTEGER DEFAULT 0');
    } catch (_) {}
  }

  Future<void> _migrateToV7(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_updates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        target TEXT NOT NULL,
        wire TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_pending_target ON pending_updates(target)');
  }

  Future<void> _migrateToV8(Database db) async {
    try {
      await db.execute(
          'ALTER TABLE groups ADD COLUMN settings_locked INTEGER DEFAULT 0');
    } catch (_) {}
    await db.execute('''
      CREATE TABLE IF NOT EXISTS seen_frames (
        conv TEXT NOT NULL,
        sender TEXT NOT NULL,
        kind TEXT NOT NULL,
        counter INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        PRIMARY KEY (conv, sender, kind, counter)
      )
    ''');
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS conversations (
        id TEXT PRIMARY KEY,
        contact_id TEXT,
        group_id TEXT,
        is_group INTEGER DEFAULT 0,
        last_message_at INTEGER,
        unread_count INTEGER DEFAULT 0,
        is_pinned INTEGER DEFAULT 0,
        is_muted INTEGER DEFAULT 0,
        is_archived INTEGER DEFAULT 0,
        restrict_saving INTEGER DEFAULT 0,
        ttl_seconds INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS groups (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        settings_locked INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_members (
        group_id TEXT NOT NULL,
        contact_id TEXT NOT NULL,
        added_at INTEGER NOT NULL,
        PRIMARY KEY (group_id, contact_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS messages (
        id TEXT PRIMARY KEY,
        conversation_id TEXT NOT NULL,
        sender_id TEXT NOT NULL,
        recipient_id TEXT NOT NULL,
        type TEXT NOT NULL,
        text TEXT,
        attachment_path TEXT,
        attachment_name TEXT,
        attachment_size INTEGER,
        created_at INTEGER NOT NULL,
        delivered_at INTEGER,
        status TEXT NOT NULL,
        nonce_counter INTEGER NOT NULL,
        signature TEXT,
        reply_to_id TEXT,
        forwarded_from TEXT,
        expires_at INTEGER,
        edited_at INTEGER,
        reactions TEXT,
        is_pinned INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS contacts (
        id TEXT PRIMARY KEY,
        display_name TEXT NOT NULL,
        ed25519_pk TEXT NOT NULL,
        x25519_pk TEXT NOT NULL,
        avatar_path TEXT,
        added_at INTEGER NOT NULL,
        verified INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_updates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        target TEXT NOT NULL,
        wire TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_pending_target ON pending_updates(target)');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS seen_frames (
        conv TEXT NOT NULL,
        sender TEXT NOT NULL,
        kind TEXT NOT NULL,
        counter INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        PRIMARY KEY (conv, sender, kind, counter)
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_msg_conv ON messages(conversation_id)');
  }

  Future<void> close() async => _db?.close();
}
