import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../services/chat_service.dart';
import '../../services/contact_service.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});
  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Contact> _contacts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await context.read<ContactService>().all();
    setState(() => _contacts = c);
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ShadowChat'),
        actions: [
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
        child: _contacts.isEmpty
            ? const Center(child: Text('Chưa có liên hệ. Quét QR để thêm.'))
            : ListView.builder(
                itemCount: _contacts.length,
                itemBuilder: (ctx, i) {
                  final c = _contacts[i];
                  return ListTile(
                    leading: CircleAvatar(child: Text(c.displayName.isNotEmpty ? c.displayName[0] : '?')),
                    title: Text(c.displayName),
                    subtitle: Text(c.verified ? 'Đã xác minh' : 'Chưa xác minh'),
                    onTap: () => _openChat(c),
                  );
                },
              ),
      ),
    );
  }
}
