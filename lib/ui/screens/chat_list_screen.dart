import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../services/chat_service.dart';
import '../../services/contact_service.dart';
import '../../services/group_service.dart';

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
            icon: const Icon(Icons.group_add),
            onPressed: () async {
              final g = await Navigator.pushNamed(context, '/create-group');
              if (g != null) _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.qr_code),
            onPressed: () => Navigator.pushNamed(context, '/qr-show'),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => Navigator.pushNamed(context, '/qr-scan'),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: (_contacts.isEmpty && _groups.isEmpty)
            ? Center(child: Text(AppLocalizations.of(context).noContacts))
            : ListView(
                children: [
                  if (_groups.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Nhóm',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    ..._groups.map((g) => ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.group)),
                          title: Text(g.name),
                          onTap: () => _openGroup(g),
                        )),
                  ],
                  if (_contacts.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Liên lạc',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    ..._contacts.map((c) => ListTile(
                          leading: CircleAvatar(
                              child: Text(c.displayName.isNotEmpty
                                  ? c.displayName[0]
                                  : '?')),
                          title: Text(c.displayName),
                          subtitle: Text(c.verified
                              ? AppLocalizations.of(context).verified
                              : AppLocalizations.of(context).unverified),
                          onTap: () => _openChat(c),
                        )),
                  ],
                ],
              ),
      ),
    );
  }
}
