import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as sqlcipher;

import '../crypto/keystore_service.dart';

class DatabaseService {
  final KeystoreService keystore;
  Database? _db;

  DatabaseService({required this.keystore});

  bool get _isDesktop => Platform.isLinux || Platform.isWindows;

  Future<Database> get db async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'shadowchat.db');

    if (_isDesktop) {
      sqfliteFfiInit();
      final factory = databaseFactoryFfi;
      return factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, v) async => _createSchema(db),
          onUpgrade: (db, oldV, newV) async {
            if (oldV < 2) await _createSchema(db);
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
      version: 2,
      onCreate: (db, v) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) await _createSchema(db);
      },
    );
    return database;
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS conversations (
        id TEXT PRIMARY KEY,
        contact_id TEXT NOT NULL,
        last_message_at INTEGER,
        unread_count INTEGER DEFAULT 0,
        is_pinned INTEGER DEFAULT 0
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
        signature TEXT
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
    await db.execute('CREATE INDEX IF NOT EXISTS idx_msg_conv ON messages(conversation_id)');
  }

  Future<void> close() async => _db?.close();
}
