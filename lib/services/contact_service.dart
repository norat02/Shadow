import 'package:sqflite/sqflite.dart';

import '../models/contact.dart';
import '../storage/database_service.dart';

class ContactService {
  final DatabaseService db;
  ContactService(this.db);

  Future<void> upsert(Contact c) async {
    final d = await db.db;
    await d.insert('contacts', c.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Contact>> all() async {
    final d = await db.db;
    final rows = await d.query('contacts', orderBy: 'added_at DESC');
    return rows.map(Contact.fromMap).toList();
  }

  Future<Contact?> get(String id) async {
    final d = await db.db;
    final rows = await d.query('contacts', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Contact.fromMap(rows.first);
  }

  Future<void> delete(String id) async {
    final d = await db.db;
    await d.delete('contacts', where: 'id = ?', whereArgs: [id]);
  }
}
