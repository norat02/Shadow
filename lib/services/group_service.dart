import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/group.dart';
import '../storage/database_service.dart';

class GroupService {
  final DatabaseService db;
  final _uuid = const Uuid();

  GroupService(this.db);

  Future<Group> createGroup({
    required String name,
    required String ownerId,
    List<String> memberContactIds = const [],
  }) async {
    final g = Group(
      id: _uuid.v4(),
      name: name,
      ownerId: ownerId,
      createdAt: DateTime.now(),
    );
    final d = await db.db;
    await d.insert('groups', g.toMap());
    for (final c in memberContactIds) {
      await d.insert('group_members', {
        'group_id': g.id,
        'contact_id': c,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    return g;
  }

  Future<List<Group>> groups() async {
    final d = await db.db;
    final rows = await d.query('groups', orderBy: 'created_at DESC');
    return rows.map(Group.fromMap).toList();
  }

  Future<Group?> getGroup(String id) async {
    final d = await db.db;
    final rows = await d.query('groups', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Group.fromMap(rows.first);
  }

  Future<List<String>> memberIds(String groupId) async {
    final d = await db.db;
    final rows = await d.query('group_members',
        where: 'group_id = ?', whereArgs: [groupId]);
    return rows.map((r) => r['contact_id'] as String).toList();
  }

  Future<void> setSettingsLocked(String groupId, bool locked) async {
    final d = await db.db;
    await d.update(
      'groups',
      {'settings_locked': locked ? 1 : 0},
      where: 'id = ?',
      whereArgs: [groupId],
    );
  }

  Future<void> addMember(String groupId, String contactId) async {
    final d = await db.db;
    await d.insert(
      'group_members',
      {
        'group_id': groupId,
        'contact_id': contactId,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeMember(String groupId, String contactId) async {
    final d = await db.db;
    await d.delete('group_members',
        where: 'group_id = ? AND contact_id = ?',
        whereArgs: [groupId, contactId]);
  }

  Future<void> deleteGroup(String groupId) async {
    final d = await db.db;
    await d.delete('group_members',
        where: 'group_id = ?', whereArgs: [groupId]);
    await d.delete('groups', where: 'id = ?', whereArgs: [groupId]);
  }
}
