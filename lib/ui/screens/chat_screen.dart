import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/contact.dart';
import '../../models/message.dart';
import '../../services/chat_service.dart';
import '../../services/session_service.dart';
import '../../theme.dart';
import '../../webrtc/peer_connection_manager.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late Contact contact;
  late String conversationId;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Message> _msgs = [];
  P2PState _state = P2PState.idle;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
    contact = args['contact'] as Contact;
    conversationId = args['conversationId'] as String;
    _ready = true;
    _load();
    _startSession();
  }

  Future<void> _load() async {
    final msgs = await context.read<ChatService>().messagesFor(conversationId);
    setState(() => _msgs = msgs);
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
    session.incoming.listen((m) {
      if (m.conversationId == conversationId && mounted) {
        setState(() => _msgs = [..._msgs, m]);
      }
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
                  await session.handleRemoteDescription(text, typeCtrl.text.trim());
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
      final msg =
          await session.sendText(conversationId: conversationId, text: text);
      setState(() => _msgs = [..._msgs, msg]);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.sendError(e.toString()))));
    }
  }

  Future<void> _sendFile() async {
    final session = context.read<SessionService>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final res = await FilePicker.platform.pickFiles();
    if (res == null || res.files.isEmpty) return;
    final path = res.files.first.path;
    if (path == null) return;
    final file = File(path);
    try {
      final msg = await session.sendFile(
          conversationId: conversationId, file: file);
      setState(() => _msgs = [..._msgs, msg]);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.sendError(e.toString()))));
    }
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
                  Text(
                    contact.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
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
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: _msgs.length,
              itemBuilder: (ctx, i) => _bubble(_msgs[i]),
            ),
          ),
          _inputBar(),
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

  String _time(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.hour)}:${two(dt.minute)}';
  }

  Widget _bubble(Message m) {
    final isMe = m.senderId == (context.read<SessionService>().self?.id);
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: Radius.circular(isMe ? 16 : 4),
      bottomRight: Radius.circular(isMe ? 4 : 16),
    );
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
          decoration: BoxDecoration(
            color: isMe
                ? ShadowTheme.bubbleOutOf(context)
                : ShadowTheme.bubbleInOf(context),
            borderRadius: radius,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: m.type == MessageType.file
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.insert_drive_file_outlined,
                            color: ShadowTheme.bubbleTimeOf(context),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              m.attachmentName ?? 'file',
                              style: TextStyle(color: ShadowTheme.bubbleTextOf(context)),
                            ),
                          ),
                          if (m.attachmentSize != null)
                            Text(
                              ' (${m.attachmentSize} B)',
                              style: TextStyle(
                                color: ShadowTheme.bubbleTimeOf(context),
                                fontSize: 11,
                              ),
                            ),
                        ],
                      )
                    : Text(
                        m.text ?? '',
                        style: TextStyle(
                          color: ShadowTheme.bubbleTextOf(context),
                          fontSize: 15,
                          height: 1.3,
                        ),
                      ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _time(m.createdAt),
                    style: TextStyle(
                      color: ShadowTheme.bubbleTimeOf(context),
                      fontSize: 11,
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    Icon(
                      m.status == MessageStatus.read
                          ? Icons.done_all
                          : m.status == MessageStatus.failed
                              ? Icons.error_outline
                              : Icons.done,
                      size: 14,
                      color: m.status == MessageStatus.read
                          ? (ShadowTheme.isDark(context)
                              ? ShadowTheme.neon
                              : ShadowTheme.purple)
                          : ShadowTheme.bubbleTimeOf(context),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _inputBar() {
    return Container(
      color: ShadowTheme.surfaceOf(context),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                icon: const Icon(Icons.attach_file),
                color: ShadowTheme.mutedOf(context),
                onPressed: _sendFile,
              ),
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).messageHint,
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
      ),
    );
  }
}
