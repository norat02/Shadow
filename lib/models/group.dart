/// A chat group (P2P, no server).
class Group {
  final String id;
  final String name;
  final String ownerId; // identity id of creator
  final DateTime createdAt;
  final bool settingsLocked;

  const Group({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.createdAt,
    this.settingsLocked = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'owner_id': ownerId,
        'created_at': createdAt.millisecondsSinceEpoch,
        'settings_locked': settingsLocked ? 1 : 0,
      };

  factory Group.fromMap(Map<String, dynamic> m) => Group(
        id: m['id'] as String,
        name: m['name'] as String,
        ownerId: m['owner_id'] as String,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        settingsLocked: (m['settings_locked'] as int? ?? 0) == 1,
      );
}

class GroupMember {
  final String groupId;
  final String contactId;
  final DateTime addedAt;

  const GroupMember({
    required this.groupId,
    required this.contactId,
    required this.addedAt,
  });

  Map<String, dynamic> toMap() => {
        'group_id': groupId,
        'contact_id': contactId,
        'added_at': addedAt.millisecondsSinceEpoch,
      };

  factory GroupMember.fromMap(Map<String, dynamic> m) => GroupMember(
        groupId: m['group_id'] as String,
        contactId: m['contact_id'] as String,
        addedAt:
            DateTime.fromMillisecondsSinceEpoch(m['added_at'] as int),
      );
}
