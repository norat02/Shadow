class Conversation {
  final String id;
  final String? contactId; // null for group conversations
  final String? groupId; // set for group conversations
  final bool isGroup;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool isPinned;
  final bool isMuted;
  final bool isArchived;
  final bool restrictSaving;
  final int ttlSeconds;

  const Conversation({
    required this.id,
    this.contactId,
    this.groupId,
    this.isGroup = false,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.isPinned = false,
    this.isMuted = false,
    this.isArchived = false,
    this.restrictSaving = false,
    this.ttlSeconds = 0,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'contact_id': contactId,
        'group_id': groupId,
        'is_group': isGroup ? 1 : 0,
        'last_message_at': lastMessageAt?.millisecondsSinceEpoch,
        'unread_count': unreadCount,
        'is_pinned': isPinned ? 1 : 0,
        'is_muted': isMuted ? 1 : 0,
        'is_archived': isArchived ? 1 : 0,
        'restrict_saving': restrictSaving ? 1 : 0,
        'ttl_seconds': ttlSeconds,
      };

  factory Conversation.fromMap(Map<String, dynamic> m) => Conversation(
        id: m['id'] as String,
        contactId: m['contact_id'] as String?,
        groupId: m['group_id'] as String?,
        isGroup: (m['is_group'] as int?) == 1,
        lastMessageAt: m['last_message_at'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['last_message_at'] as int)
            : null,
        unreadCount: (m['unread_count'] as int?) ?? 0,
        isPinned: (m['is_pinned'] as int?) == 1,
        isMuted: (m['is_muted'] as int?) == 1,
        isArchived: (m['is_archived'] as int?) == 1,
        restrictSaving: (m['restrict_saving'] as int?) == 1,
        ttlSeconds: (m['ttl_seconds'] as int?) ?? 0,
      );
}
