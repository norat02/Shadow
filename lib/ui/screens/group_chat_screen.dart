import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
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
import '../widgets/message_actions.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_list.dart';

class GroupChatScreen extends StatefulWidget {
  const GroupChatScreen({super.key, this.group});

  /// Optional value used when the chat is embedded in the wide layout.
  final Group? group;

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  late Group group;
  late String conversationId;
  List<Contact> _members = [];
  final _input = TextEditingController();
  List<Message> _msgs = [];
  final Map<String, P2PState> _memberState = {};
  bool _ready = false;
  Message? _replyTo;
  int _ttlSeconds = 0;
  bool _restrictSaving = false;
  bool _locked = false;
  DateTime? _lastSend;
  Timer? _expiryTimer;
  StreamSubscription<Message>? _incomingSub;
  StreamSubscription<String>? _deletionSub;
  StreamSubscription<String>? _settingSub;
  StreamSubscription<String>? _updateSub;
  late ChatService _chat;
  ScreenshotGuard? _guard;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    if (widget.group != null) {
      group = widget.group!;
    } else {
      final args =
          ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
      group = args['group'] as Group;
    }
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
    _updateSub?.cancel();
    if (_locked) _guard?.popLock();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final groupService = context.read<GroupService>();
    final contactService = context.read<ContactService>();
    final keys = context.read<SessionService>().keys;
    await _chat.deleteExpired(conversationId);
    final conv = await _chat.getConversation(conversationId);
    final msgs = await _chat.messagesFor(conversationId);
    await _chat.markRead(conversationId);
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
        _chat.markRead(conversationId);
      }
    });
    _deletionSub = session.deletions.listen((convId) async {
      if (convId != conversationId || !mounted) return;
      final msgs = await _chat.messagesFor(conversationId);
      if (mounted) setState(() => _msgs = msgs);
    });
    _settingSub = session.settingsChanged.listen((convId) async {
      if (convId != conversationId || !mounted) return;
      final groupService = context.read<GroupService>();
      final conv = await _chat.getConversation(conversationId);
      final updatedGroup = await groupService.getGroup(group.id);
      if (!mounted) return;
      setState(() {
        if (updatedGroup != null) group = updatedGroup;
        if (conv != null) {
          _ttlSeconds = conv.ttlSeconds;
          _restrictSaving = conv.restrictSaving;
        }
      });
      await _syncLock();
    });
    _updateSub = session.messageUpdates.listen((convId) async {
      if (convId != conversationId || !mounted) return;
      final msgs = await _chat.messagesFor(conversationId);
      if (mounted) setState(() => _msgs = msgs);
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
                decoration: const InputDecoration(labelText: 'Remote type'),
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
    if (_lastSend != null &&
        DateTime.now().difference(_lastSend!).inSeconds < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gửi quá nhanh, vui lòng đợi')),
      );
      return;
    }
    _input.clear();
    _lastSend = DateTime.now();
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
    final l10n = AppLocalizations.of(context);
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
            if (isMe && m.type == MessageType.text)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(l10n.editMessage),
                onTap: () {
                  Navigator.pop(ctx);
                  _editMessage(m);
                },
              ),
            ListTile(
              leading: const Icon(Icons.add_reaction_outlined),
              title: Text(l10n.react),
              onTap: () {
                Navigator.pop(ctx);
                _reactTo(m);
              },
            ),
            ListTile(
              leading: const Icon(Icons.push_pin_outlined),
              title: Text(m.isPinned ? l10n.unpinMessage : l10n.pinMessage),
              onTap: () {
                Navigator.pop(ctx);
                _togglePinMessage(m);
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
              title: const Text('Xóa cho tôi'),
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

  Future<void> _editMessage(Message m) async {
    final text = await showEditMessageDialog(context, m);
    if (text == null || !mounted) return;
    final session = context.read<SessionService>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await session.sendEditText(
        conversationId: conversationId,
        messageId: m.id,
        text: text,
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    }
    final msgs = await _chat.messagesFor(conversationId);
    if (mounted) setState(() => _msgs = msgs);
  }

  Future<void> _reactTo(Message m) async {
    final session = context.read<SessionService>();
    final selfId = session.self?.id;
    await showReactionPicker(context, m, selfId, (emoji, remove) async {
      try {
        await session.sendReaction(
          conversationId: conversationId,
          messageId: m.id,
          emoji: emoji,
          remove: remove,
        );
      } catch (_) {}
      final msgs = await _chat.messagesFor(conversationId);
      if (mounted) setState(() => _msgs = msgs);
    });
  }

  Future<void> _togglePinMessage(Message m) async {
    final session = context.read<SessionService>();
    try {
      await session.sendPinMessage(
        conversationId: conversationId,
        messageId: m.id,
        pinned: !m.isPinned,
      );
    } catch (_) {}
    final msgs = await _chat.messagesFor(conversationId);
    if (mounted) setState(() => _msgs = msgs);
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
                      backgroundColor:
                          ShadowTheme.avatarColor(t.title),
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
    final existing = await chats.getConversation(chosen.convId);
    if (existing == null) {
      await chats.upsertConversation(Conversation(
        id: chosen.convId,
        contactId: chosen.contact?.id,
        groupId: chosen.group?.id,
        isGroup: chosen.isGroup,
      ));
    }
    final self = session.self;
    final fromName = m.senderId == self?.id
        ? 'Bạn'
        : '${_senderName(m.senderId)} (${group.name})';
    await chats.forwardMessage(
      source: m,
      targetConversationId: chosen.convId,
      senderId: session.self?.id,
      forwardedFrom: fromName,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã chuyển tiếp đến ${chosen.title}')),
    );
  }

  bool _canChangeSettings() {
    final selfId = context.read<SessionService>().self?.id;
    if (group.settingsLocked && selfId != group.ownerId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chủ nhóm đã khóa quyền đổi cài đặt')),
      );
      return false;
    }
    return true;
  }

  Future<void> _chooseTtl() async {
    if (!_canChangeSettings()) return;
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Hẹn giờ xóa tin nhắn'),
        children: messageTtlOptions.entries
            .map((e) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(ctx, e.key),
                  child: Text(
                    e.key == _ttlSeconds ? '${e.value} ✓' : e.value,
                  ),
                ))
            .toList(),
      ),
    );
    if (chosen == null || !mounted) return;
    final session = context.read<SessionService>();
    await _chat.updateConversationSettings(conversationId, ttlSeconds: chosen);
    await session.sendChatSettings(
      conversationId: conversationId,
      restrictSaving: _restrictSaving,
      ttlSeconds: chosen,
    );
    if (mounted) setState(() => _ttlSeconds = chosen);
  }

  Future<void> _toggleRestrictSaving() async {
    if (!_canChangeSettings()) return;
    final next = !_restrictSaving;
    final session = context.read<SessionService>();
    await _chat.updateConversationSettings(
      conversationId,
      restrictSaving: next,
    );
    await session.sendChatSettings(
      conversationId: conversationId,
      restrictSaving: next,
      ttlSeconds: _ttlSeconds,
    );
    if (!mounted) return;
    setState(() => _restrictSaving = next);
    await _syncLock();
  }

  String _ttlLabel() => messageTtlLabel(_ttlSeconds);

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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Chủ nhóm: ${group.ownerId}'),
              if (isOwner)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Khóa đổi cài đặt nhóm'),
                  subtitle: const Text(
                      'Chỉ chủ nhóm được đổi hẹn giờ xóa/cấm lưu'),
                  value: group.settingsLocked,
                  onChanged: (v) async {
                    await groupService.setSettingsLocked(group.id, v);
                    await session.sendGroupSettingsLock(
                      conversationId: conversationId,
                      groupId: group.id,
                      locked: v,
                    );
                    if (!mounted) return;
                    setState(() {
                      group = Group(
                        id: group.id,
                        name: group.name,
                        ownerId: group.ownerId,
                        createdAt: group.createdAt,
                        settingsLocked: v,
                      );
                    });
                    setDialog(() {});
                  },
                ),
              const SizedBox(height: 8),
              const Text('Thành viên:'),
              SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    ..._members.map((m) => ListTile(
                          title: Text(m.displayName),
                          trailing: isOwner
                              ? IconButton(
                                  icon: const Icon(
                                      Icons.remove_circle_outline),
                                  onPressed: () async {
                                    await groupService.removeMember(
                                        group.id, m.id);
                                    if (!mounted) return;
                                    setState(() => _members.remove(m));
                                    setDialog(() {});
                                  },
                                )
                              : null,
                        )),
                    if (isOwner)
                      ListTile(
                        leading: const Icon(Icons.person_add),
                        title: const Text('Thêm thành viên'),
                        onTap: () async {
                          final contacts = await contactService.all();
                          final existing = _members.map((m) => m.id).toSet();
                          final candidates = contacts
                              .where((c) => !existing.contains(c.id))
                              .toList();
                          if (!mounted) return;
                          final chosen = await showDialog<Contact>(
                            context: context,
                            builder: (c) => SimpleDialog(
                              title: const Text('Chọn thành viên'),
                              children: candidates
                                  .map((cc) => SimpleDialogOption(
                                        onPressed: () =>
                                            Navigator.pop(c, cc),
                                        child: Text(cc.displayName),
                                      ))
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
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
          ],
        ),
      ),
    );
  }

  Message? _findMessage(String? id) {
    if (id == null) return null;
    for (final m in _msgs) {
      if (m.id == id) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Flexible(
              child: Text(
                '${group.name} (${_members.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_restrictSaving) ...[
              const SizedBox(width: 4),
              const Icon(Icons.lock, size: 14),
            ],
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.group),
            tooltip: 'Thành viên',
            onPressed: _showMembers,
          ),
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
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'ttl') _chooseTtl();
              if (value == 'restrict') _toggleRestrictSaving();
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'ttl',
                child: Text('Hẹn giờ xóa: ${_ttlLabel()}'),
              ),
              PopupMenuItem(
                value: 'restrict',
                child: Text(
                  _restrictSaving
                      ? 'Bỏ cấm lưu nội dung'
                      : 'Cấm lưu nội dung',
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (_restrictSaving)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Nội dung được bảo vệ: không thể chuyển tiếp hoặc chụp màn hình',
                      style: TextStyle(
                        fontSize: 12,
                        color: ShadowTheme.mutedOf(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_ttlSeconds > 0)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'Tin nhắn mới tự xóa sau ${_ttlLabel()}',
                    style: TextStyle(
                      fontSize: 12,
                      color: ShadowTheme.mutedOf(context),
                    ),
                  ),
                ],
              ),
            ),
          _pinnedBanner(),
          Expanded(
            child: MessageListView(
              messages: _msgs,
              selfId: context.read<SessionService>().self?.id,
              findMessage: _findMessage,
              onLongPress: _showMessageMenu,
            ),
          ),
          _inputBar(),
        ],
      ),
    );
  }

  Widget _pinnedBanner() {
    Message? pinned;
    for (final m in _msgs) {
      if (m.isPinned) pinned = m;
    }
    if (pinned == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.push_pin, size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${AppLocalizations.of(context).pinnedMessage}: ${messagePreview(pinned)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: ShadowTheme.mutedOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputBar() {
    return Container(
      color: ShadowTheme.surfaceOf(context),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_replyTo != null)
              Container(
                margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                decoration: BoxDecoration(
                  color: ShadowTheme.cardOf(context),
                  borderRadius: BorderRadius.circular(10),
                  border: const Border(
                    left: BorderSide(color: ShadowTheme.purple, width: 3),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Đang trả lời',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: ShadowTheme.purple,
                            ),
                          ),
                          Text(
                            messagePreview(_replyTo!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _replyTo = null),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.attach_file),
                    color: ShadowTheme.mutedOf(context),
                    onPressed: _showAttachSheet,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: 'Tin nhắn nhóm',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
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
            ),
          ],
        ),
      ),
    );
  }
}
