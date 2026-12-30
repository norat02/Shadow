import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../services/chat_service.dart';
import '../../services/contact_service.dart';
import '../../services/group_service.dart';
import '../../theme.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});
  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Contact> _contacts = [];
  List<Group> _groups = [];
  List<Conversation> _conversations = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final contactService = context.read<ContactService>();
    final groupService = context.read<GroupService>();
    final chatService = context.read<ChatService>();
    final c = await contactService.all();
    final g = await groupService.groups();
    final convs = await chatService.conversations();
    if (!mounted) return;
    setState(() {
      _contacts = c;
      _groups = g;
      _conversations = convs;
    });
  }

  Conversation? _convFor(String id) {
    for (final c in _conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> _openChat(Contact contact) async {
    final chat = context.read<ChatService>();
    final convId = 'conv_${contact.id}';
    final existing = await chat.getConversation(convId);
    if (existing == null) {
      await chat.upsertConversation(
        Conversation(id: convId, contactId: contact.id),
      );
    }
    if (!mounted) return;
    Navigator.pushNamed(context, '/chat', arguments: {
      'contact': contact,
      'conversationId': convId,
    });
  }

  Future<void> _openGroup(Group group) async {
    final convId = 'group_${group.id}';
    final chat = context.read<ChatService>();
    final existing = await chat.getConversation(convId);
    if (existing == null) {
      await chat.upsertConversation(
        Conversation(id: convId, groupId: group.id, isGroup: true),
      );
    }
    if (!mounted) return;
    Navigator.pushNamed(context, '/group-chat', arguments: {
      'group': group,
    });
  }

  String _timeLabel(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.day == now.day &&
        dt.month == now.month &&
        dt.year == now.year) {
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).chatListTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.group_add_outlined),
            tooltip: 'New group',
            onPressed: () async {
              final g = await Navigator.pushNamed(context, '/create-group');
              if (g != null) _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_2),
            tooltip: 'My QR',
            onPressed: () => Navigator.pushNamed(context, '/qr-show'),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan QR',
            onPressed: () => Navigator.pushNamed(context, '/qr-scan'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: (_contacts.isEmpty && _groups.isEmpty)
            ? ListView(
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 64,
                            color: ShadowTheme.mutedOf(context),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppLocalizations.of(context).noContacts,
                            style: TextStyle(color: ShadowTheme.mutedOf(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : ListView(
                children: [
                  ..._groups.map(
                    (g) {
                      final conv = _convFor('group_${g.id}');
                      return _ChatRow(
                        title: g.name,
                        subtitle: 'Group',
                        icon: Icons.group,
                        color: ShadowTheme.avatarColor(g.name),
                        time: _timeLabel(conv?.lastMessageAt),
                        unread: conv?.unreadCount ?? 0,
                        onTap: () => _openGroup(g),
                      );
                    },
                  ),
                  ..._contacts.map(
                    (c) {
                      final conv = _convFor('conv_${c.id}');
                      return _ChatRow(
                        title: c.displayName,
                        subtitle: c.verified
                            ? AppLocalizations.of(context).verified
                            : AppLocalizations.of(context).unverified,
                        icon: c.verified ? null : Icons.person,
                        color: ShadowTheme.avatarColor(c.displayName),
                        initials: c.displayName.isNotEmpty
                            ? c.displayName[0].toUpperCase()
                            : '?',
                        time: _timeLabel(conv?.lastMessageAt),
                        unread: conv?.unreadCount ?? 0,
                        onTap: () => _openChat(c),
                      );
                    },
                  ),
                ],
              ),
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.icon,
    this.initials,
    this.time = '',
    this.unread = 0,
  });

  final String title;
  final String subtitle;
  final String color;
  final VoidCallback onTap;
  final IconData? icon;
  final String? initials;
  final String time;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: color,
        child: icon != null
            ? Icon(icon, color: Colors.white)
            : Text(
                initials ?? '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          if (time.isNotEmpty)
            Text(
              time,
              style: TextStyle(
                color: ShadowTheme.mutedOf(context),
                fontSize: 12,
              ),
            ),
        ],
      ),
      subtitle: Row(
        children: [
          Expanded(
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: ShadowTheme.mutedOf(context), fontSize: 14),
            ),
          ),
          if (unread > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: ShadowTheme.purple,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      onTap: onTap,
    );
  }
}
