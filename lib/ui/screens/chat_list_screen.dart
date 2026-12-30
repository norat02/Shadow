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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final contactService = context.read<ContactService>();
    final groupService = context.read<GroupService>();
    final c = await contactService.all();
    final g = await groupService.groups();
    if (!mounted) return;
    setState(() {
      _contacts = c;
      _groups = g;
    });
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
                    (g) => _ChatRow(
                      title: g.name,
                      subtitle: 'Group',
                      icon: Icons.group,
                      color: ShadowTheme.avatarColor(g.name),
                      onTap: () => _openGroup(g),
                    ),
                  ),
                  ..._contacts.map(
                    (c) => _ChatRow(
                      title: c.displayName,
                      subtitle: c.verified
                          ? AppLocalizations.of(context).verified
                          : AppLocalizations.of(context).unverified,
                      icon: c.verified ? null : Icons.person,
                      color: ShadowTheme.avatarColor(c.displayName),
                      initials: c.displayName.isNotEmpty
                          ? c.displayName[0].toUpperCase()
                          : '?',
                      onTap: () => _openChat(c),
                    ),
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
  });

  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;
  final String? initials;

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
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: ShadowTheme.mutedOf(context), fontSize: 14),
      ),
      onTap: onTap,
    );
  }
}
