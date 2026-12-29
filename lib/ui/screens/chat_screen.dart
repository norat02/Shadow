import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/contact.dart';
import '../../models/message.dart';
import '../../services/chat_service.dart';
import '../../services/session_service.dart';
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
    final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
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
    final remoteCtrl = TextEditingController();
    final typeCtrl = TextEditingController(text: 'answer');
    final iceCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context).manualConnectTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppLocalizations.of(context).localSdpLabel),
              SelectableText(session.localDescription?.sdp ?? 'chưa có'),
              const SizedBox(height: 12),
              TextField(controller: remoteCtrl, decoration: InputDecoration(labelText: AppLocalizations.of(context).remoteSdpLabel)),
              TextField(controller: typeCtrl, decoration: InputDecoration(labelText: AppLocalizations.of(context).remoteTypeLabel)),
              TextField(controller: iceCtrl, decoration: InputDecoration(labelText: AppLocalizations.of(context).remoteIceLabel)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(AppLocalizations.of(context).close)),
          ElevatedButton(
            onPressed: () async {
              await session.handleRemoteDescription(remoteCtrl.text, typeCtrl.text.trim());
              if (iceCtrl.text.trim().isNotEmpty) {
                try {
                  // ignore: avoid_dynamic_calls
                } catch (_) {}
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(AppLocalizations.of(context).apply),
          ),
        ],
      ),
    );
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    final session = context.read<SessionService>();
    try {
      final msg = await session.sendText(conversationId: conversationId, text: text);
      setState(() => _msgs = [..._msgs, msg]);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).sendError(e.toString()))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(contact.displayName),
        actions: [
          IconButton(
            icon: const Icon(Icons.link),
            onPressed: _openConnectDialog,
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: _statusChip(),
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

  Widget _statusChip() {
    String label;
    Color color;
    switch (_state) {
      case P2PState.connectedDirect:
        label = AppLocalizations.of(context).statusDirect;
        color = Colors.green;
        break;
      case P2PState.connectedRelay:
        label = AppLocalizations.of(context).statusRelay;
        color = Colors.orange;
        break;
      case P2PState.connecting:
        label = AppLocalizations.of(context).statusConnecting;
        color = Colors.blue;
        break;
      case P2PState.failed:
        label = AppLocalizations.of(context).statusFailed;
        color = Colors.red;
        break;
      default:
        label = AppLocalizations.of(context).statusDisconnected;
        color = Colors.grey;
    }
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 11, color: Colors.white)),
      backgroundColor: color,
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
        child: Text(m.text ?? ''),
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
                decoration: InputDecoration(hintText: AppLocalizations.of(context).messageHint),
              ),
            ),
            IconButton(icon: const Icon(Icons.send), onPressed: _send),
          ],
        ),
      ),
    );
  }
}
