import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/contact.dart';
import '../../models/conversation.dart';
import '../../models/group.dart';
import '../../models/message.dart';
import '../../services/chat_service.dart';
import '../../services/contact_service.dart';
import '../../services/group_service.dart';
import '../../services/session_service.dart';
import '../../webrtc/peer_connection_manager.dart';

class GroupChatScreen extends StatefulWidget {
  const GroupChatScreen({super.key});
  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  late Group group;
  late String conversationId;
  List<Contact> _members = [];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Message> _msgs = [];
  final Map<String, P2PState> _memberState = {};
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
    group = args['group'] as Group;
    conversationId = 'group_${group.id}';
    _ready = true;
    _load();
    _startSession();
  }

  Future<void> _load() async {
    final chatService = context.read<ChatService>();
    final groupService = context.read<GroupService>();
    final contactService = context.read<ContactService>();
    final keys = context.read<SessionService>().keys;
    final msgs = await chatService.messagesFor(conversationId);
    final memberIds = await groupService.memberIds(group.id);
    final contacts = <Contact>[];
    for (final id in memberIds) {
      final c = await contactService.get(id);
      if (c != null) contacts.add(c);
    }
    if (!mounted) return;
    setState(() {
      _msgs = msgs;
      _members = contacts;
    });
    // ensure conversation exists
    final conv = await chatService.getConversation(conversationId);
    if (conv == null) {
      await chatService.upsertConversation(Conversation(
        id: conversationId,
        groupId: group.id,
        isGroup: true,
      ));
    }
    // Only the owner creates the group key. Members receive it from the owner.
    final me = await keys.loadIdentity();
    final ck = await keys.loadConversationKey(conversationId);
    if (ck == null && me != null && me.id == group.ownerId) {
      await keys.createConversationKey(conversationId);
    }
  }

  Future<void> _startSession() async {
    final session = context.read<SessionService>();
    session.self = await session.keys.loadIdentity();
    for (final m in _members) {
      _memberState[m.id] = P2PState.idle;
    }
    session.incoming.listen((m) {
      if (m.conversationId == conversationId && mounted) {
        setState(() => _msgs = [..._msgs, m]);
      }
    });
    setState(() {});
  }

  Future<void> _connectMember(Contact contact) async {
    final session = context.read<SessionService>();
    session.self = await session.keys.loadIdentity();
    await session.startGroupPeer(
      contact: contact,
      conversationId: conversationId,
      onState: (s) {
        if (mounted) setState(() => _memberState[contact.id] = s);
        if (s == P2PState.connectedDirect || s == P2PState.connectedRelay) {
          _maybeDistributeKey(contact);
        }
      },
      onLocalIce: (_) {},
    );
    await session.createGroupOffer(contact.id);
    if (!mounted) return;
    await _openBundleDialog(contact);
  }

  /// If I am the owner, send the group key to a connected member.
  Future<void> _maybeDistributeKey(Contact contact) async {
    final session = context.read<SessionService>();
    session.self ??= await session.keys.loadIdentity();
    final self = session.self;
    if (self == null || self.id != group.ownerId) return;
    await session.distributeGroupKey(
      groupId: group.id,
      conversationId: conversationId,
      members: [contact],
    );
  }

  Future<void> _distributeToAll() async {
    final session = context.read<SessionService>();
    session.self ??= await session.keys.loadIdentity();
    final self = session.self;
    if (self == null || self.id != group.ownerId) return;
    await session.distributeGroupKey(
      groupId: group.id,
      conversationId: conversationId,
      members: _members,
    );
  }

  Future<void> _openBundleDialog(Contact contact) async {
    final session = context.read<SessionService>();
    final bundleCtrl = TextEditingController();
    final typeCtrl = TextEditingController(text: 'answer');
    final localBundle = await session.buildGroupLocalBundle(contact.id);
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Kết nối ${contact.displayName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Local SDP bundle:'),
              SelectableText(
                  localBundle.isNotEmpty ? localBundle : 'chưa có'),
              const SizedBox(height: 12),
              TextField(
                controller: bundleCtrl,
                maxLines: 4,
                decoration:
                    const InputDecoration(labelText: 'Remote bundle'),
              ),
              TextField(
                controller: typeCtrl,
                decoration:
                    const InputDecoration(labelText: 'Remote type'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng')),
          ElevatedButton(
            onPressed: () async {
              final text = bundleCtrl.text.trim();
              try {
                if (text.startsWith('{') || _looksLikeBase64Bundle(text)) {
                  await session.applyGroupRemoteBundle(contact.id, text);
                } else {
                  await session.handleGroupRemoteDescription(
                      contact.id, text, typeCtrl.text.trim());
                }
              } catch (_) {}
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    );
  }

  bool _looksLikeBase64Bundle(String s) {
    try {
      final d = base64Decode(s);
      return d.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    final session = context.read<SessionService>();
    final messenger = ScaffoldMessenger.of(context);
    final memberIds = _members.map((m) => m.id).toList();
    await _distributeToAll();
    try {
      final msg = await session.sendGroupText(
        conversationId: conversationId,
        groupId: group.id,
        text: text,
        memberContactIds: memberIds,
      );
      setState(() => _msgs = [..._msgs, msg]);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('Lỗi gửi: $e')));
    }
  }

  Future<void> _sendFile() async {
    final session = context.read<SessionService>();
    final messenger = ScaffoldMessenger.of(context);
    final res = await FilePicker.platform.pickFiles();
    if (res == null || res.files.isEmpty) return;
    final path = res.files.first.path;
    if (path == null) return;
    final file = File(path);
    final memberIds = _members.map((m) => m.id).toList();
    await _distributeToAll();
    try {
      final msg = await session.sendGroupFile(
        conversationId: conversationId,
        groupId: group.id,
        file: file,
        memberContactIds: memberIds,
      );
      setState(() => _msgs = [..._msgs, msg]);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('Lỗi gửi: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(group.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.fingerprint),
            tooltip: 'Mã số mã hóa',
            onPressed: () => Navigator.pushNamed(context, '/encryption-code',
                arguments: {
                  'conversationId': conversationId,
                  'title': group.name,
                  'isGroup': true,
                  'ownerId': group.ownerId,
                }),
          ),
          IconButton(
            icon: const Icon(Icons.link),
            tooltip: 'Kết nối thành viên',
            onPressed: () async {
              if (_members.isEmpty) return;
              final chosen = await showDialog<Contact>(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: const Text('Chọn thành viên để kết nối'),
                  children: _members
                      .map((m) => SimpleDialogOption(
                            onPressed: () => Navigator.pop(ctx, m),
                            child: Text(m.displayName),
                          ))
                      .toList(),
                ),
              );
              if (chosen != null) await _connectMember(chosen);
            },
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text('${_members.length} thành viên',
                style: const TextStyle(fontSize: 11)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemCount: _msgs.length,
              itemBuilder: (ctx, i) => _bubble(_msgs[i]),
            ),
          ),
          _inputBar(),
        ],
      ),
    );
  }

  Widget _bubble(Message m) {
    final isMe = m.senderId == (context.read<SessionService>().self?.id);
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF7C3AED) : const Color(0xFF1C1C2E),
          borderRadius: BorderRadius.circular(12),
        ),
        child: m.type == MessageType.file
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.insert_drive_file,
                      color: Colors.white70),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      m.attachmentName ?? 'file',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  if (m.attachmentSize != null)
                    Text(' (${m.attachmentSize} B)',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11)),
                ],
              )
            : Text(m.text ?? ''),
      ),
    );
  }

  Widget _inputBar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                decoration: const InputDecoration(hintText: 'Tin nhắn nhóm'),
              ),
            ),
            IconButton(
                icon: const Icon(Icons.attach_file),
                onPressed: _sendFile),
            IconButton(icon: const Icon(Icons.send), onPressed: _send),
          ],
        ),
      ),
    );
  }
}
