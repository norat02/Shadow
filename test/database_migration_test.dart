import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shadowchat_zero_max/crypto/keystore_service.dart';
import 'package:shadowchat_zero_max/storage/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MemoryKeystore extends KeystoreService {
  final Map<String, String> _values = {};

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }

  @override
  Future<bool> containsKey(String key) async => _values.containsKey(key);
}

Future<void> _createV4Schema(Database db) async {
  await db.execute('''
    CREATE TABLE conversations (
      id TEXT PRIMARY KEY,
      contact_id TEXT,
      group_id TEXT,
      is_group INTEGER DEFAULT 0,
      last_message_at INTEGER,
      unread_count INTEGER DEFAULT 0,
      is_pinned INTEGER DEFAULT 0,
      restrict_saving INTEGER DEFAULT 0,
      ttl_seconds INTEGER DEFAULT 0
    )
  ''');
  await db.execute('''
    CREATE TABLE groups (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      owner_id TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE group_members (
      group_id TEXT NOT NULL,
      contact_id TEXT NOT NULL,
      added_at INTEGER NOT NULL,
      PRIMARY KEY (group_id, contact_id)
    )
  ''');
  await db.execute('''
    CREATE TABLE messages (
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
      expires_at INTEGER
    )
  ''');
  await db.execute('''
    CREATE TABLE contacts (
      id TEXT PRIMARY KEY,
      display_name TEXT NOT NULL,
      ed25519_pk TEXT NOT NULL,
      x25519_pk TEXT NOT NULL,
      avatar_path TEXT,
      added_at INTEGER NOT NULL,
      verified INTEGER DEFAULT 0
    )
  ''');
  await db.execute(
      'CREATE INDEX idx_msg_conv ON messages(conversation_id)');
}

Future<void> _createV7Schema(Database db) async {
  await _createV4Schema(db);
  await db.execute(
      'ALTER TABLE conversations ADD COLUMN is_muted INTEGER DEFAULT 0');
  await db.execute(
      'ALTER TABLE conversations ADD COLUMN is_archived INTEGER DEFAULT 0');
  await db.execute('ALTER TABLE messages ADD COLUMN edited_at INTEGER');
  await db.execute('ALTER TABLE messages ADD COLUMN reactions TEXT');
  await db.execute(
      'ALTER TABLE messages ADD COLUMN is_pinned INTEGER DEFAULT 0');
  await db.execute('''
    CREATE TABLE pending_updates (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      target TEXT NOT NULL,
      wire TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )
  ''');
}

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('shadow_mig_');
  });

  tearDown(() {
    tempDir.deleteSync(recursive: true);
  });

  Future<Database> openRaw(String path, int version,
      Future<void> Function(Database) onCreate) {
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: (db, v) => onCreate(db),
      ),
    );
  }

  test('migration v4 -> v7 (pending_updates) -> v8 (seen_frames + lock)',
      () async {
    final path = p.join(tempDir.path, 'v4.db');
    final raw = await openRaw(path, 4, _createV4Schema);
    await raw.insert('conversations', {
      'id': 'conv_a',
      'contact_id': 'a',
      'ttl_seconds': 30,
    });
    await raw.insert('messages', {
      'id': 'm1',
      'conversation_id': 'conv_a',
      'sender_id': 'a',
      'recipient_id': 'me',
      'type': 'text',
      'text': 'old message',
      'created_at': 1000,
      'status': 'delivered',
      'nonce_counter': 1,
    });
    await raw.insert('groups', {
      'id': 'g1',
      'name': 'G',
      'owner_id': 'a',
      'created_at': 1000,
    });
    await raw.close();

    final db = DatabaseService(
      keystore: _MemoryKeystore(),
      pathOverride: path,
    );
    final d = await db.db;
    expect(await d.getVersion(), 8);

    // v5 columns
    final convCols =
        (await d.rawQuery('PRAGMA table_info(conversations)'))
            .map((r) => r['name'])
            .toSet();
    expect(convCols, containsAll(['is_muted', 'is_archived']));
    final conv = (await d.query('conversations', where: 'id = ?', whereArgs: ['conv_a'])).first;
    expect(conv['ttl_seconds'], 30);
    expect(conv['is_muted'], 0);

    // v6 columns and preserved data
    final msgCols = (await d.rawQuery('PRAGMA table_info(messages)'))
        .map((r) => r['name'])
        .toSet();
    expect(msgCols, containsAll(['edited_at', 'reactions', 'is_pinned']));
    final msg = (await d.query('messages', where: 'id = ?', whereArgs: ['m1'])).first;
    expect(msg['text'], 'old message');

    // v7 table created while migrating through v7
    final tables = (await d.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'table'"))
        .map((r) => r['name'])
        .toSet();
    expect(tables, containsAll(['pending_updates', 'seen_frames']));

    // v8 group column defaults to unlocked
    final groupCols = (await d.rawQuery('PRAGMA table_info(groups)'))
        .map((r) => r['name'])
        .toSet();
    expect(groupCols, contains('settings_locked'));
    final group =
        (await d.query('groups', where: 'id = ?', whereArgs: ['g1'])).first;
    expect(group['settings_locked'], 0);

    await db.close();
  });

  test('migration v7 -> v8 keeps pending_updates rows and adds seen_frames',
      () async {
    final path = p.join(tempDir.path, 'v7.db');
    final raw = await openRaw(path, 7, _createV7Schema);
    await raw.insert('pending_updates', {
      'target': 'd:conv_a',
      'wire': '{"kind":"msg_delete","id":"m1"}',
      'created_at': 2000,
    });
    await raw.insert('groups', {
      'id': 'g1',
      'name': 'G',
      'owner_id': 'a',
      'created_at': 1000,
    });
    await raw.close();

    final db = DatabaseService(
      keystore: _MemoryKeystore(),
      pathOverride: path,
    );
    final d = await db.db;
    expect(await d.getVersion(), 8);

    final rows = await d.query('pending_updates');
    expect(rows.length, 1);
    expect(rows.first['target'], 'd:conv_a');
    expect(rows.first['wire'], '{"kind":"msg_delete","id":"m1"}');

    final tables = (await d.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'table'"))
        .map((r) => r['name'])
        .toSet();
    expect(tables, contains('seen_frames'));

    final groupCols = (await d.rawQuery('PRAGMA table_info(groups)'))
        .map((r) => r['name'])
        .toSet();
    expect(groupCols, contains('settings_locked'));

    // Inserting into the new table works.
    await d.insert('seen_frames', {
      'conv': 'conv_a',
      'sender': 'a',
      'kind': 'update',
      'counter': 99,
      'created_at': 3000,
    });
    expect((await d.query('seen_frames')).length, 1);

    await db.close();
  });
}
