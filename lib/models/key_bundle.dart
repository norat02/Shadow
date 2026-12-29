/// Per-conversation symmetric key (AES-256) + ratchet state.
class ConversationKey {
  final String conversationId;
  final String aesKeyBase64;
  final int generation;
  final DateTime createdAt;
  final bool revoked;

  const ConversationKey({
    required this.conversationId,
    required this.aesKeyBase64,
    required this.generation,
    required this.createdAt,
    this.revoked = false,
  });

  Map<String, dynamic> toMap() => {
        'conversation_id': conversationId,
        'aes_key': aesKeyBase64,
        'generation': generation,
        'created_at': createdAt.millisecondsSinceEpoch,
        'revoked': revoked ? 1 : 0,
      };

  factory ConversationKey.fromMap(Map<String, dynamic> m) => ConversationKey(
        conversationId: m['conversation_id'] as String,
        aesKeyBase64: m['aes_key'] as String,
        generation: m['generation'] as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        revoked: (m['revoked'] as int?) == 1,
      );
}
