import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../storage/database_service.dart';

class ChatService {
  final DatabaseService db;
  final _uuid = const Uuid();
  ChatService(this.db);

  Future<void> upsertConversation(Conversation c) async {
    final d = await db.db;
    await d.insert('conversations', c.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Conversation>> conversations() async {
    final d = await db.db;
    final rows = await d.query('conversations', orderBy: 'last_message_at DESC');
    return rows.map(Conversation.fromMap).toList();
  }

  Future<Conversation?> getConversation(String id) async {
    final d = await db.db;
    final rows = await d.query('conversations', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Conversation.fromMap(rows.first);
  }

  Future<void> deleteConversation(String id) async {
    final d = await db.db;
    await d.delete('messages', where: 'conversation_id = ?', whereArgs: [id]);
    await d.delete('conversations', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> insertMessage(Message m) async {
    final d = await db.db;
    await d.insert('messages', m.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Message>> messagesFor(String conversationId, {int limit = 200}) async {
    final d = await db.db;
    final rows = await d.query(
      'messages',
      where: 'conversation_id = ?',
      whereArgs: [conversationId],
      orderBy: 'created_at ASC',
      limit: limit,
    );
    return rows.map(Message.fromMap).toList();
  }

  Future<Message?> messageById(String id) async {
    final d = await db.db;
    final rows =
        await d.query('messages', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Message.fromMap(rows.first);
  }

  Future<void> editMessage(String id, String text, DateTime editedAt) async {
    final d = await db.db;
    await d.update(
      'messages',
      {'text': text, 'edited_at': editedAt.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Adds or removes [senderId]'s reaction on a message.
  Future<void> setReaction(
    String messageId,
    String emoji,
    String senderId, {
    bool remove = false,
  }) async {
    final msg = await messageById(messageId);
    if (msg == null) return;
    final reactions = <String, List<String>>{};
    msg.reactions.forEach((k, v) => reactions[k] = List<String>.from(v));
    for (final key in reactions.keys.toList()) {
      reactions[key]!.remove(senderId);
      if (reactions[key]!.isEmpty) reactions.remove(key);
    }
    if (!remove) {
      reactions.putIfAbsent(emoji, () => []).add(senderId);
    }
    final d = await db.db;
    await d.update(
      'messages',
      {'reactions': jsonEncode(reactions)},
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> setMessagePinned(String messageId, bool pinned) async {
    final d = await db.db;
    await d.update(
      'messages',
      {'is_pinned': pinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> deleteMessage(String messageId) async {
    final d = await db.db;
    await d.delete('messages', where: 'id = ?', whereArgs: [messageId]);
  }

  /// Removes messages whose auto-delete timer has expired.
  Future<void> deleteExpired(String conversationId) async {
    final d = await db.db;
    await d.delete(
      'messages',
      where: 'conversation_id = ? AND expires_at IS NOT NULL AND expires_at <= ?',
      whereArgs: [conversationId, DateTime.now().millisecondsSinceEpoch],
    );
  }

  Future<void> updateConversationSettings(
    String id, {
    bool? restrictSaving,
    int? ttlSeconds,
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
  }) async {
    final d = await db.db;
    final values = <String, Object?>{};
    if (restrictSaving != null) values['restrict_saving'] = restrictSaving ? 1 : 0;
    if (ttlSeconds != null) values['ttl_seconds'] = ttlSeconds;
    if (isPinned != null) values['is_pinned'] = isPinned ? 1 : 0;
    if (isMuted != null) values['is_muted'] = isMuted ? 1 : 0;
    if (isArchived != null) values['is_archived'] = isArchived ? 1 : 0;
    if (values.isEmpty) return;
    await d.update('conversations', values, where: 'id = ?', whereArgs: [id]);
  }

  /// Saves a local copy of [source] into another conversation.
  Future<Message> forwardMessage({
    required Message source,
    required String targetConversationId,
    String? senderId,
    String? forwardedFrom,
  }) async {
    final resolvedSender = senderId ?? source.senderId;
    final resolvedRecipient = targetConversationId.startsWith('group_')
        ? targetConversationId.substring('group_'.length)
        : targetConversationId.startsWith('conv_')
            ? targetConversationId.substring('conv_'.length)
            : targetConversationId;
    final copy = Message(
      id: _uuid.v4(),
      conversationId: targetConversationId,
      senderId: resolvedSender,
      recipientId: resolvedRecipient,
      type: source.type,
      text: source.text,
      attachmentPath: source.attachmentPath,
      attachmentName: source.attachmentName,
      attachmentSize: source.attachmentSize,
      createdAt: DateTime.now(),
      status: MessageStatus.sent,
      nonceCounter: 0,
      forwardedFrom: forwardedFrom ?? 'Tin nhắn',
    );
    await insertMessage(copy);
    return copy;
  }

  /// Resets the unread badge when a conversation is opened.
  Future<void> markRead(String conversationId) async {
    final d = await db.db;
    await d.update('conversations', {'unread_count': 0},
        where: 'id = ?', whereArgs: [conversationId]);
  }

  /// Latest message for every conversation, keyed by conversation id.
  Future<Map<String, Message>> latestMessages() async {
    final d = await db.db;
    final rows = await d.rawQuery('''
      SELECT m.* FROM messages m
      INNER JOIN (
        SELECT conversation_id, MAX(created_at) AS max_at
        FROM messages GROUP BY conversation_id
      ) l ON m.conversation_id = l.conversation_id
        AND m.created_at = l.max_at
      ORDER BY m.created_at DESC
    ''');
    final result = <String, Message>{};
    for (final r in rows) {
      final m = Message.fromMap(r);
      result.putIfAbsent(m.conversationId, () => m);
    }
    return result;
  }

  /// Searches message text and attachment names across all conversations.
  Future<List<Message>> searchMessages(String query, {int limit = 50}) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final d = await db.db;
    final like = '%${_escapeLike(q)}%';
    final rows = await d.query(
      'messages',
      where: "(text LIKE ? ESCAPE '\\' OR attachment_name LIKE ? ESCAPE '\\')",
      whereArgs: [like, like],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(Message.fromMap).toList();
  }

  static String _escapeLike(String s) => s
      .replaceAll('\\', '\\\\')
      .replaceAll('%', '\\%')
      .replaceAll('_', '\\_');

  Future<void> updateStatus(String messageId, MessageStatus status) async {
    final d = await db.db;
    await d.update('messages', {'status': status.name},
        where: 'id = ?', whereArgs: [messageId]);
  }

  Future<int> nextCounter(String conversationId, {String? senderId}) async {
    final d = await db.db;
    final rows = senderId == null
        ? await d.rawQuery(
            'SELECT MAX(nonce_counter) as m FROM messages WHERE conversation_id = ?',
            [conversationId])
        : await d.rawQuery(
            'SELECT MAX(nonce_counter) as m FROM messages WHERE conversation_id = ? AND sender_id = ?',
            [conversationId, senderId]);
    final m = rows.first['m'];
    return (m == null ? 0 : (m as int)) + 1;
  }

  /// Stores an encrypted, signed frame until its peer is connected again.
  Future<void> queuePendingUpdate(String target, String wire) async {
    final d = await db.db;
    await d.insert('pending_updates', {
      'target': target,
      'wire': wire,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await d.rawDelete(
      'DELETE FROM pending_updates WHERE target = ? AND id NOT IN '
      '(SELECT id FROM pending_updates WHERE target = ? ORDER BY id DESC LIMIT 200)',
      [target, target],
    );
  }

  Future<List<Map<String, Object?>>> pendingUpdatesFor(String target) async {
    final d = await db.db;
    return d.query(
      'pending_updates',
      where: 'target = ?',
      whereArgs: [target],
      orderBy: 'id ASC',
    );
  }

  Future<void> deletePendingUpdate(int id) async {
    final d = await db.db;
    await d.delete('pending_updates', where: 'id = ?', whereArgs: [id]);
  }

  /// True if an update/control frame with this counter was already accepted.
  Future<bool> hasSeenFrame(
      String conv, String sender, String kind, int counter) async {
    final d = await db.db;
    final rows = await d.query(
      'seen_frames',
      columns: ['counter'],
      where: 'conv = ? AND sender = ? AND kind = ? AND counter = ?',
      whereArgs: [conv, sender, kind, counter],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> markFrameSeen(
      String conv, String sender, String kind, int counter) async {
    final d = await db.db;
    await d.insert(
      'seen_frames',
      {
        'conv': conv,
        'sender': sender,
        'kind': kind,
        'counter': counter,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<bool> isReplay(String conversationId, int counter,
      {String? senderId}) async {
    final d = await db.db;
    final rows = senderId == null
        ? await d.query('messages',
            where: 'conversation_id = ? AND nonce_counter >= ?',
            whereArgs: [conversationId, counter])
        : await d.query('messages',
            where:
                'conversation_id = ? AND sender_id = ? AND nonce_counter >= ?',
            whereArgs: [conversationId, senderId, counter]);
    return rows.isNotEmpty;
  }
}
