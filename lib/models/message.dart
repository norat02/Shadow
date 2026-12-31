import 'dart:convert';

enum MessageStatus { pending, sent, delivered, read, failed }
enum MessageType { text, image, video, file, voice }

class Message {
  final String id;
  final String conversationId;
  final String senderId;
  final String recipientId;
  final MessageType type;
  final String? text;
  final String? attachmentPath;
  final String? attachmentName;
  final int? attachmentSize;
  final DateTime createdAt;
  final DateTime? deliveredAt;
  final MessageStatus status;
  final int nonceCounter;
  final String? signature;
  final String? replyToId;
  final String? forwardedFrom;
  final DateTime? expiresAt;
  final DateTime? editedAt;
  final Map<String, List<String>> reactions;
  final bool isPinned;

  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.recipientId,
    required this.type,
    this.text,
    this.attachmentPath,
    this.attachmentName,
    this.attachmentSize,
    required this.createdAt,
    this.deliveredAt,
    this.status = MessageStatus.pending,
    required this.nonceCounter,
    this.signature,
    this.replyToId,
    this.forwardedFrom,
    this.expiresAt,
    this.editedAt,
    this.reactions = const {},
    this.isPinned = false,
  });

  Message copyWith({
    MessageStatus? status,
    DateTime? deliveredAt,
    String? attachmentPath,
    String? text,
    String? replyToId,
    String? forwardedFrom,
    DateTime? expiresAt,
    DateTime? editedAt,
    Map<String, List<String>>? reactions,
    bool? isPinned,
  }) =>
      Message(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        recipientId: recipientId,
        type: type,
        text: text ?? this.text,
        attachmentPath: attachmentPath ?? this.attachmentPath,
        attachmentName: attachmentName,
        attachmentSize: attachmentSize,
        createdAt: createdAt,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        status: status ?? this.status,
        nonceCounter: nonceCounter,
        signature: signature,
        replyToId: replyToId ?? this.replyToId,
        forwardedFrom: forwardedFrom ?? this.forwardedFrom,
        expiresAt: expiresAt ?? this.expiresAt,
        editedAt: editedAt ?? this.editedAt,
        reactions: reactions ?? this.reactions,
        isPinned: isPinned ?? this.isPinned,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'recipient_id': recipientId,
        'type': type.name,
        'text': text,
        'attachment_path': attachmentPath,
        'attachment_name': attachmentName,
        'attachment_size': attachmentSize,
        'created_at': createdAt.millisecondsSinceEpoch,
        'delivered_at': deliveredAt?.millisecondsSinceEpoch,
        'status': status.name,
        'nonce_counter': nonceCounter,
        'signature': signature,
        'reply_to_id': replyToId,
        'forwarded_from': forwardedFrom,
        'expires_at': expiresAt?.millisecondsSinceEpoch,
        'edited_at': editedAt?.millisecondsSinceEpoch,
        'reactions': jsonEncode(reactions),
        'is_pinned': isPinned ? 1 : 0,
      };

  factory Message.fromMap(Map<String, dynamic> m) => Message(
        id: m['id'] as String,
        conversationId: m['conversation_id'] as String,
        senderId: m['sender_id'] as String,
        recipientId: m['recipient_id'] as String,
        type: MessageType.values.firstWhere((e) => e.name == m['type']),
        text: m['text'] as String?,
        attachmentPath: m['attachment_path'] as String?,
        attachmentName: m['attachment_name'] as String?,
        attachmentSize: m['attachment_size'] as int?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        deliveredAt: m['delivered_at'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['delivered_at'] as int)
            : null,
        status: MessageStatus.values.firstWhere((e) => e.name == m['status']),
        nonceCounter: m['nonce_counter'] as int,
        signature: m['signature'] as String?,
        replyToId: m['reply_to_id'] as String?,
        forwardedFrom: m['forwarded_from'] as String?,
        expiresAt: m['expires_at'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['expires_at'] as int)
            : null,
        editedAt: m['edited_at'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['edited_at'] as int)
            : null,
        reactions: _decodeReactions(m['reactions'] as String?),
        isPinned: (m['is_pinned'] as int?) == 1,
      );

  static Map<String, List<String>> _decodeReactions(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final out = <String, List<String>>{};
        decoded.forEach((emoji, ids) {
          if (ids is List) {
            out[emoji] = ids.map((e) => e.toString()).toList();
          }
        });
        return out;
      }
    } catch (_) {}
    return const {};
  }
}
