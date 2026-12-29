/// A local or remote identity.
class Identity {
  final String id; // uuid
  final String displayName;
  final String ed25519PublicKey; // base64
  final String x25519PublicKey; // base64
  final DateTime createdAt;

  const Identity({
    required this.id,
    required this.displayName,
    required this.ed25519PublicKey,
    required this.x25519PublicKey,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'display_name': displayName,
        'ed25519_pk': ed25519PublicKey,
        'x25519_pk': x25519PublicKey,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Identity.fromMap(Map<String, dynamic> m) => Identity(
        id: m['id'] as String,
        displayName: m['display_name'] as String,
        ed25519PublicKey: m['ed25519_pk'] as String,
        x25519PublicKey: m['x25519_pk'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}
