class Contact {
  final String id;
  final String displayName;
  final String ed25519PublicKey;
  final String x25519PublicKey;
  final String? avatarPath;
  final DateTime addedAt;
  final bool verified;

  const Contact({
    required this.id,
    required this.displayName,
    required this.ed25519PublicKey,
    required this.x25519PublicKey,
    this.avatarPath,
    required this.addedAt,
    this.verified = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'display_name': displayName,
        'ed25519_pk': ed25519PublicKey,
        'x25519_pk': x25519PublicKey,
        'avatar_path': avatarPath,
        'added_at': addedAt.millisecondsSinceEpoch,
        'verified': verified ? 1 : 0,
      };

  factory Contact.fromMap(Map<String, dynamic> m) => Contact(
        id: m['id'] as String,
        displayName: m['display_name'] as String,
        ed25519PublicKey: m['ed25519_pk'] as String,
        x25519PublicKey: m['x25519_pk'] as String,
        avatarPath: m['avatar_path'] as String?,
        addedAt: DateTime.fromMillisecondsSinceEpoch(m['added_at'] as int),
        verified: (m['verified'] as int?) == 1,
      );
}
