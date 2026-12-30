import 'dart:async';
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
import '../../services/screenshot_guard.dart';
import '../../services/session_service.dart';
import '../../theme.dart';
import '../../webrtc/peer_connection_manager.dart';
import '../widgets/forward_target.dart';
import '../widgets/message_bubble.dart';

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
  Message? _replyTo;
  int _ttlSeconds = 0;
  bool _restrictSaving = false;
  bool _locked = false;
  Timer? _expiryTimer;
  StreamSubscription<Message>? _incomingSub;
  StreamSubscription<String>? _deletionSub;
  StreamSubscription<String>? _settingSub;
  late ChatService _chat;
  ScreenshotGuard? _guard;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
    group = args['group'] as Group;
    conversationId = 'group_${group.id}';
    _chat = context.read<ChatService>();
    _guard = context.read<ScreenshotGuard>();
    _ready = true;
    _load();
    _startSession();
    _expiryTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _purgeExpired(),
    );
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _incomingSub?.cancel();
    _deletionSub?.cancel();
    _settingSub?.cancel();
    if (_locked) _guard?.popLock();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final groupService = context.read<GroupService>();
    final contactService = context.read<ContactService>();
    final keys = context.read<SessionService>().keys;
    await _chat.deleteExpired(conversationId);
    final conv = await _chat.getConversation(conversationId);
    final msgs = await _chat.messagesFor(conversationId);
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
      _ttlSeconds = conv?.ttlSeconds ?? 0;
      _restrictSaving = conv?.restrictSaving ?? false;
    });
    // ensure conversation exists
    if (conv == null) {
      await _chat.upsertConversation(Conversation(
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
    await _syncLock();
  }

  Future<void> _syncLock() async {
    if (_restrictSaving && !_locked) {
      _locked = true;
      await _guard?.pushLock();
    } else if (!_restrictSaving && _locked) {
      _locked = false;
      await _guard?.popLock();
    }
  }

  Future<void> _purgeExpired() async {
    if (!mounted) return;
    final now = DateTime.now();
    final hasExpired = _msgs.any(
      (m) => m.expiresAt != null && !m.expiresAt!.isAfter(now),
    );
    if (!hasExpired) return;
    await _chat.deleteExpired(conversationId);
    final msgs = await _chat.messagesFor(conversationId);
    if (mounted) setState(() => _msgs = msgs);
  }

  Future<void> _startSession() async {
    final session = context.read<SessionService>();
    session.self = await session.keys.loadIdentity();
    for (final m in _members) {
      _memberState[m.id] = P2PState.idle;
    }
    _incomingSub = session.incoming.listen((m) {
      if (m.conversationId == conversationId && mounted) {
        setState(() => _msgs = [..._msgs, m]);
      }
    });
    _deletionSub = session.deletions.listen((convId) async {
      if (convId != conversationId || !mounted) return;
      final msgs = await _chat.messagesFor(conversationId);
      if (mounted) setState(() => _msgs = msgs);
    });
    _settingSub = session.settingsChanged.listen((convId) async {
      if (convId != conversationId || !mounted) return;
      final conv = await _chat.getConversation(conversationId);
      if (conv == null || !mounted) return;
      setState(() {
        _ttlSeconds = conv.ttlSeconds;
        _restrictSaving = conv.restrictSaving;
      });
      await _syncLock();
    });
    if (mounted) setState(() {});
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
        replyToId: _replyTo?.id,
        expireSeconds: _ttlSeconds,
      );
      setState(() {
        _msgs = [..._msgs, msg];
        _replyTo = null;
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Lỗi gửi: $e')));
    }
  }

  Future<void> _pickAndSend(MessageType kind) async {
    final session = context.read<SessionService>();
    final messenger = ScaffoldMessenger.of(context);
    final res = await FilePicker.platform.pickFiles(
      type: kind == MessageType.image
          ? FileType.image
          : kind == MessageType.video
              ? FileType.video
              : kind == MessageType.voice
                  ? FileType.audio
                  : FileType.any,
    );
    if (res == null || res.files.isEmpty) return;
    final path = res.files.first.path;
    if (path == null) return;
    final memberIds = _members.map((m) => m.id).toList();
    await _distributeToAll();
    try {
      final msg = await session.sendGroupFile(
        conversationId: conversationId,
        groupId: group.id,
        file: File(path),
        memberContactIds: memberIds,
        type: kind,
        replyToId: _replyTo?.id,
        expireSeconds: _ttlSeconds,
      );
      if (!mounted) return;
      setState(() {
        _msgs = [..._msgs, msg];
        _replyTo = null;
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Lỗi gửi: $e')));
    }
  }

  Future<void> _showAttachSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Ảnh'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndSend(MessageType.image);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Video'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndSend(MessageType.video);
              },
            ),
            ListTile(
              leading: const Icon(Icons.mic_none),
              title: const Text('Âm thanh'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndSend(MessageType.voice);
              },
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: const Text('Tệp'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndSend(MessageType.file);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMessageMenu(Message m) async {
    final isMe = m.senderId == context.read<SessionService>().self?.id;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Trả lời'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _replyTo = m);
              },
            ),
            ListTile(
              leading: Icon(_restrictSaving ? Icons.lock_outline : Icons.shortcut),
              title: const Text('Chuyển tiếp'),
              subtitle:
                  _restrictSaving ? const Text('Nội dung được bảo vệ') : null,
              enabled: !_restrictSaving,
              onTap: _restrictSaving ? null : () {
                Navigator.pop(ctx);
                _forward(m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Xö�a ho tìi'),
              onTap: () {
                Navigator.pop(ctx);
                _deleteMessage(m, forAll: false);
              },
            ),
            if (isMe)
              ListTile(
                leading: Icon(Icons.delete_forever,
                    color: Theme.of(context).colorScheme.error),
                title: Text('Xóa cho mọi người',
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
                onTap: () {
                  Navigator.pop(ctx);
                  _deleteMessage(m, forAll: true);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteMessage(Message m, {required bool forAll}) async {
    final session = context.read<SessionService>();
    await _chat.deleteMessage(m.id);
    if (forAll) {
      await session.deleteMessageEverywhere(conversationId, m.id);
    }
    if (!mounted) return;
    setState(() {
      _msgs = _msgs.where((e) => e.id != m.id).toList();
      if (_replyTo?.id == m.id) _replyTo = null;
    });
  }

  String _senderName(String senderId) {
    for (final m in _members) {
      if (m.id == senderId) return m.displayName;
    }
    return 'Thành viên';
  }

  Future<void> _forward(Message m) async {
    if (_restrictSaving) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Không thể chuyển tiếp: nội dung được bảo vệ')),
      );
      return;
    }
    final chats = context.read<ChatService>();
    final contactService = context.read<ContactService>();
    final groupService = context.read<GroupService>();
    final session = context.read<SessionService>();
    final contacts = await contactService.all();
    final groups = await groupService.groups();
    if (!mounted) return;
    final targets = <ForwardTarget>[];
    for (final c in contacts) {
      final id = 'conv_${c.id}';
      final conv = await chats.getConversation(id);
      targets.add(ForwardTarget(
        convId: id,
        title: c.displayName,
        isGroup: false,
        restricted: conv?.restrictSaving ?? false,
        contact: c,
      ));
    }
    for (final g in groups) {
      final id = 'group_${g.id}';
      if (id == conversationId) continue;
      final conv = await chats.getConversation(id);
      targets.add(ForwardTarget(
        convId: id,
        title: g.name,
        isGroup: true,
        restricted: conv?.restrictSaving ?? false,
        group: g,
      ));
    }
    if (!mounted) return;
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có cuộc trò chuyện để chuyển tiếp')),
      );
      return;
    }
    final chosen = await showDialog<ForwardTarget>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Chuyển tiếp đến'),
        children: targets
            .map((t) => SimpleDialogOption(
                  onPressed:
                      t.restricted ? null : () => Navigator.pop(ctx, t),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: ShadowTheme.avatarColor(t.title),
                      child: Icon(
                        t.isGroup ? Icons.group : Icons.person,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    title: Text(t.title),
                    subtitle: t.restricted
                        ? const Text('Không thể chuyển tiếp (cấm lưu nội dung)')
                        : null,
                  ),
                ))
            .toList(),
      ),
    );
    if (chosen == null || !mounted) return;

  Future<void> _showMembers() async {
    final groupService = context.read<GroupService>();
    final contactService = context.read<ContactService>();
    final session = context.read<SessionService>();
    final selfId = session.self?.id;
    final isOwner = selfId != null && selfId == group.ownerId;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(group.name),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Chủ nhóm: ${group.ownerId}'),
              const SizedBox(height: 8),
              const Text('Thành viên:'),
              SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shirnkWrap: true,
                  children: [
                    ..._members.map((m) => ListTile(
                      title: Text(m.displayName),
                      trailing: isOwner
                          ? IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () async {
                                await groupService.removeMember(group.id, m.id);
                                 if (!mounted) return;
                                 setState(() => _members.remove(m));
                                 setDialog(() {});
                              },
                           )
                          : null,
                      )).toList(),
                  if (isOwner)
                    ListTile(
                      leading: const Icon(Icons.person_add),
                      title: const Text('Add member'),
                      onTap: () async {
                        final contacts = await contactService.all();
                        final existing = _members.map((m) => m.id).toSet();
                        final candidates =
                            contacts.where((c) => !existing.contains(c.id)).toList();
                        if (!mounted) return;
                        final chosen = await showDialog<Contact>(
                          context: context,
                          builder: (c) => SimpleDialog(
                            title: const Text('Select member'),
                            children: candidates
                                .map((cc) => SimpleDialogOption(
                                    onPressed: () => Navigator.pop(c, cc),
                                    child: Text(cc.displayName),
                                  )),
                              .toList(),
                          ),
                       );
                        if (chosen == null) return;
                        await groupService.addMember(group.id, chosen.id);
                        if (!mounted) return;
                        setState(() => _members.add(chosen));
                        setDialog(() {});
                      },
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  ListTile _buildMessage(Message m) {
    final isMe = m.senderId == context.read<SessionService>().self?.id;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: ShadowTheme.avatarColor(m_senderName(m.senderId)),
        child: Text(
          m_senderName(m.senderId).substring(0, 1).toUpperCase(),
          style: const TextStyle(color: Colors.white),
        ),
      ),
      title: Text(_senderName(m.senderId)),
      subtitle: Text(m.content),
      trailing: Text(m.createdAt.toString().hide"),
    );
  }

  Future<void> _sendNotification(Message m) async {
    if (m.senderId == context.read<SessionService>().self?.id) return;
    final session = context.read<SessionService>();
    await session.sendMOTICATION(m);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeController>().mode;
    return Scaffold(
      appBar: AppBar(title: Text('${group.name} (${_members.length})),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              itemCount: _msgs.length,
              itemBuilder: (ctx, i) => _buildMessage(_msgs[i]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(16),
            child: Row((
              crossAxisAlignment: CrossAisAlignment.end,
              children: [
                TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText: 'Tin nhốn nóm',
                    isDense: true,
                  ),
                ),
                const SizedBox(redith: 6),
                IconButton.filled(
                  onPressed: _send,
                  style: IconButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.send, size: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
