import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/contact.dart';
import '../../models/conversation.dart';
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

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.contact, this.conversationId});

  /// Optional values used when the chat is embedded in the wide layout.
  final Contact? contact;
  final String? conversationId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late Contact contact;
  late String conversationId;
  final _input = TextEditingController();
  List<Message> _msgs = [];
  bool _showEmoji = false;
  static const _emojis = [
    '😀', '😂', '😍', '🥰', '😎', '🤔', '😢', '😡',
    '👍', '👎', '👏', '🙏', '❤️', '🔥', '🎉', '✅',
    '👌', '😘', '🤝', '💪', '🥳', '😴', '🤯', '😱',
  ];
  P2PState _state = P2PState.idle;
  bool _ready = false;
  Message? _replyTo;
  int _ttlSeconds = 0;
  bool _restrictSaving = false;
  bool _locked = false;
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
    if (widget.contact != null && widget.conversationId != null) {
      contact = widget.contact!;
      conversationId = widget.conversationId!;
    } else {
      final args =
          ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
      contact = args['contact'] as Contact;
      conversationId = args['conversationId'] as String;
    }
    _chat = context.read<ChatService>();
    _guard = context.read<ScreenshotGuard>();
    _input.addListener(_onInputChanged);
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
    _input.removeListener(_onInputChanged);
    _input.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    await _chat.deleteExpired(conversationId);
    final conv = await _chat.getConversation(conversationId);
    final msgs = await _chat.messagesFor(conversationId);
    await _chat.markRead(conversationId);
    if (!mounted) return;
    setState(() {
      _msgs = msgs;
      _ttlSeconds = conv?.ttlSeconds ?? 0;
      _restrictSaving = conv?.restrictSaving ?? false;
    });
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
    await session.startPeer(
      contact: contact,
      conversationId: conversationId,
      onState: (s) => setState(() => _state = s),
      onLocalIce: (_) {},
    );
    await session.createOffer();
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
      final conv = await _chat.getConversation(conversationId);
      if (conv == null || !mounted) return;
      setState(() {
        _ttlSeconds = conv.ttlSeconds;
        _restrictSaving = conv.restrictSaving;
      });
      await _syncLock();
    });
    _updateSub = session.messageUpdates.listen((convId) async {
      if (convId != conversationId || !mounted) return;
      final msgs = await _chat.messagesFor(conversationId);
      if (mounted) setState(() => _msgs = msgs);
    });
  }

  Future<void> _openConnectDialog() async {
    final session = context.read<SessionService>();
    final bundleCtrl = TextEditingController();
    final typeCtrl = TextEditingController(text: 'answer');
    final localBundle = await session.buildLocalBundle();
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context).manualConnectTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppLocalizations.of(context).localSdpLabel),
              SelectableText(localBundle.isNotEmpty ? localBundle : 'chưa có'),
              const SizedBox(height: 12),
              TextField(
                controller: bundleCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                    labelText: AppLocalizations.of(context).remoteSdpLabel),
              ),
              TextField(
                controller: typeCtrl,
                decoration: InputDecoration(
                    labelText: AppLocalizations.of(context).remoteTypeLabel),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(context).close)),
          ElevatedButton(
            onPressed: () async {
              final text = bundleCtrl.text.trim();
              try {
                if (text.startsWith('{') || _looksLikeBase64Bundle(text)) {
                  await session.applyRemoteBundle(text);
                } else {
                  await session
                      .handleRemoteDescription(text, typeCtrl.text.trim());
                }
              } catch (_) {}
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(AppLocalizations.of(context).apply),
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
    final l10n = AppLocalizations.of(context);
    try {
      final msg = await session.sendText(
        conversationId: conversationId,
        text: text,
        replyToId: _replyTo?.id,
        expireSeconds: _ttlSeconds,
      );
      setState(() {
        _msgs = [..._msgs, msg];
        _replyTo = null;
      });
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.sendError(e.toString()))));
    }
  }

  Future<void> _sendVoice() async {
    await _pickAndSend(MessageType.voice);
  }

  Future<void> _pickAndSend(MessageType kind) async {
    final session = context.read<SessionService>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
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
    try {
      final msg = await session.sendFile(
        conversationId: conversationId,
        file: File(path),
        type: kind,
        replyToId: _replyTo?.id,
        expireSeconds: _ttlSeconds,
      );
      setState(() {
        _msgs = [..._msgs, msg];
        _replyTo = null;
      });
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.sendError(e.toString()))));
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
                  _deleteMessage(m, forAll: false);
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
      if (id == conversationId) continue;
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
    final fromName = m.senderId == self?.id ? 'Bạn' : contact.displayName;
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

  Future<void> _chooseTtl() async {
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
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: ShadowTheme.avatarColor(contact.displayName),
              child: Text(
                contact.displayName.isNotEmpty
                    ? contact.displayName[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          contact.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_restrictSaving) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.lock, size: 14),
                      ],
                    ],
                  ),
                  Text(
                    _statusLabel(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: _statusColor(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.verified_user_outlined),
            tooltip: 'Mã số mã hóa',
            onPressed: () => Navigator.pushNamed(context, '/encryption-code',
                arguments: {
                  'conversationId': conversationId,
                  'title': contact.displayName,
                  'isGroup': false,
                }),
          ),
          IconButton(
            icon: const Icon(Icons.link),
            tooltip: 'Manual connect',
            onPressed: _openConnectDialog,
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

  String _statusLabel() {
    switch (_state) {
      case P2PState.connectedDirect:
        return AppLocalizations.of(context).statusDirect;
      case P2PState.connectedRelay:
        return AppLocalizations.of(context).statusRelay;
      case P2PState.connecting:
        return AppLocalizations.of(context).statusConnecting;
      case P2PState.failed:
        return AppLocalizations.of(context).statusFailed;
      default:
        return AppLocalizations.of(context).statusDisconnected;
    }
  }

  Color _statusColor() {
    switch (_state) {
      case P2PState.connectedDirect:
        return ShadowTheme.isDark(context)
            ? ShadowTheme.neonGreen
            : const Color(0xFF2E9E5B);
      case P2PState.connectedRelay:
        return Colors.orangeAccent;
      case P2PState.connecting:
        return ShadowTheme.isDark(context)
            ? ShadowTheme.neon
            : ShadowTheme.purple;
      case P2PState.failed:
        return Theme.of(context).colorScheme.error;
      default:
        return ShadowTheme.mutedOf(context);
    }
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
                      textInputAction: TextInputAction.newline,
                      onTap: () {
                        if (_showEmoji) setState(() => _showEmoji = false);
                      },
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(context).messageHint,
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _showEmoji
                          ? Icons.keyboard_outlined
                          : Icons.emoji_emotions_outlined,
                    ),
                    color: ShadowTheme.mutedOf(context),
                    tooltip: AppLocalizations.of(context).emoji,
                    onPressed: () =>
                        setState(() => _showEmoji = !_showEmoji),
                  ),
                  const SizedBox(width: 2),
                  IconButton.filled(
                    onPressed:
                        _input.text.trim().isEmpty ? _sendVoice : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: Icon(
                      _input.text.trim().isEmpty
                          ? Icons.mic_none
                          : Icons.send,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            if (_showEmoji)
              Container(
                height: 190,
                width: double.infinity,
                color: ShadowTheme.cardOf(context),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: _emojis
                        .map(
                          (e) => InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              _input.text = _input.text + e;
                              _input.selection = TextSelection.collapsed(
                                  offset: _input.text.length);
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Text(e, style: const TextStyle(fontSize: 24)),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
