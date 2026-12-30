import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/bot_service.dart';
import '../../theme.dart';

enum _Step { name, username, done }

class _Message {
  const _Message(this.text, {this.fromUser = false, this.token});

  final String text;
  final bool fromUser;
  final String? token;
}

class BotSettingsScreen extends StatefulWidget {
  const BotSettingsScreen({super.key});
  @override
  State<BotSettingsScreen> createState() => _BotSettingsScreenState();
}

class _BotSettingsScreenState extends State<BotSettingsScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<_Message> _messages = [];
  _Step _step = _Step.name;
  String? _username;
  String? _token;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = await context.read<BotService>().loadToken();
    if (!mounted) return;
    setState(() {
      _messages.clear();
      _step = _Step.name;
      _username = null;
      _token = null;
      _messages.add(
        const _Message(
          'Alright, a new bot. How are we going to call it? '
          'Please choose a name for your bot.',
        ),
      );
      if (token != null && token.isNotEmpty) {
        _token = token;
        _step = _Step.done;
        try {
          final m = Map<String, dynamic>.from(jsonDecode(token) as Map);
          _username = (m['name'] as String?) ?? 'Bot';
          _messages.add(
            _Message(
              'You already have a bot: @$_username. Send /newbot to create '
              'another one.',
            ),
          );
        } catch (_) {}
      }
    });
    _scrollDown();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _add(_Message message) {
    setState(() => _messages.add(message));
    _scrollDown();
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _busy || _step == _Step.done) return;
    _inputCtrl.clear();
    if (_step == _Step.name) {
      _add(_Message(text, fromUser: true));
      setState(() => _step = _Step.username);
      _add(
        const _Message(
          "Good. Now let's choose a username for your bot. It must end in "
          '`bot`. Like this, for example: TetrisBot or tetris_bot. '
          "With Telegram Premium, it can also end in 'agent', 'ai', 'app' or "
          "'game'.",
        ),
      );
      return;
    }

    // Username step.
    if (!RegExp(r'^[A-Za-z0-9_]{3,32}$').hasMatch(text) ||
        !text.toLowerCase().endsWith('bot')) {
      _add(_Message(text, fromUser: true));
      _add(
        const _Message(
          'Sorry, this username is invalid. Use 3-32 letters, numbers or '
          'underscores, and end with `bot`. Try again.',
        ),
      );
      return;
    }

    setState(() => _busy = true);
    _add(_Message(text, fromUser: true));
    try {
      final bots = context.read<BotService>();
      final raw = await bots.createToken(name: text);
      if (!mounted) return;
      setState(() {
        _username = text;
        _token = raw;
        _step = _Step.done;
        _busy = false;
      });
      _add(
        _Message(
          'Done! Congratulations on your new bot. You will find it at '
          't.me/$text. You can now add a description, about section and '
          'profile picture for your bot.',
        ),
      );
      _add(
        _Message(
          'Use this token to access the HTTP API. Keep your token secure '
          'and store it safely, it can be used by anyone to control your bot.',
          token: raw,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _add(_Message('Could not create bot: $e'));
    }
  }

  void _newBot() {
    _inputCtrl.clear();
    _load();
  }

  Future<void> _copyToken(String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Token copied to clipboard')),
    );
  }

  Future<void> _pasteToken() async {
    final ctrl = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Use existing bot token'),
        content: TextField(
          controller: ctrl,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'Paste bot token (JSON)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (raw == null || raw.isEmpty) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final bot = await context.read<BotService>().saveToken(raw);
      if (!mounted) return;
      setState(() => _busy = false);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved bot: ${bot.displayName}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invalid token: $e')),
      );
    }
  }

  Future<void> _deleteBot() async {
    await context.read<BotService>().clearToken();
    if (!mounted) return;
    _inputCtrl.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final done = _step == _Step.done;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: ShadowTheme.purple,
              child: Icon(Icons.smart_toy, size: 18, color: Colors.white),
            ),
            SizedBox(width: 10),
            Text('BotFather'),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'paste') {
                _pasteToken();
              } else if (value == 'delete') {
                _deleteBot();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'paste',
                child: Text('Use existing token'),
              ),
              if (_token != null)
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete bot'),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                if (message.fromUser) {
                  return _UserBubble(message: message);
                }
                return _BotBubble(
                  message: message,
                  onCopy: message.token == null
                      ? null
                      : () => _copyToken(message.token!),
                );
              },
            ),
          ),
          if (done)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _newBot,
                      icon: const Icon(Icons.add),
                      label: const Text('Create another bot'),
                    ),
                  ),
                  if (_token != null) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _copyToken(_token!),
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copy token'),
                    ),
                  ],
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      enabled: !done && !_busy,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: done
                            ? 'Bot created'
                            : _step == _Step.name
                                ? 'Bot name'
                                : 'Bot username, e.g. TetrisBot',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: done || _busy ? null : _send,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.message});

  final _Message message;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(left: 48, bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF8B5CF6), Color(0xFFFF6B5A)],
          ),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Text(message.text, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}

class _BotBubble extends StatelessWidget {
  const _BotBubble({required this.message, this.onCopy});

  final _Message message;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(right: 40, bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: ShadowTheme.cardOf(context),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.text),
            if (message.token != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ShadowTheme.bgOf(context),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  message.token!,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: ShadowTheme.isDark(context)
                        ? ShadowTheme.neon
                        : ShadowTheme.purple,
                  ),
                ),
              ),
              if (onCopy != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onCopy,
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copy token'),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
