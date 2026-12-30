import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/contact.dart';
import '../../services/bot_service.dart';

class BotSettingsScreen extends StatefulWidget {
  const BotSettingsScreen({super.key});
  @override
  State<BotSettingsScreen> createState() => _BotSettingsScreenState();
}

class _BotSettingsScreenState extends State<BotSettingsScreen> {
  final _tokenCtrl = TextEditingController();
  Contact? _bot;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = await context.read<BotService>().loadToken();
    if (!mounted) return;
    setState(() {
      _tokenCtrl.text = token ?? '';
      _bot = null;
      if (token != null && token.isNotEmpty) {
        try {
          final m = Map<String, dynamic>.from(jsonDecode(token) as Map);
          _bot = Contact(
            id: m['id'] as String,
            displayName: (m['name'] as String?) ?? 'Bot',
            ed25519PublicKey: m['ed25519PublicKey'] as String,
            x25519PublicKey: m['x25519PublicKey'] as String,
            addedAt: DateTime.now(),
            verified: true,
          );
        } catch (_) {}
      }
    });
  }

  Future<void> _save() async {
    final text = _tokenCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      final bot = await context.read<BotService>().saveToken(text);
      if (!mounted) return;
      setState(() => _bot = bot);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Đã lưu bot: ${bot.displayName}')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Token không hợp lệ: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final bots = context.read<BotService>();
    final nameCtrl = TextEditingController(text: 'MyBot');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tạo bot mới'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'Tên bot'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()),
              child: const Text('Tạo')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    setState(() => _busy = true);
    final raw = await bots.createToken(name: name);
    if (!mounted) return;
    setState(() {
      _tokenCtrl.text = raw;
      _busy = false;
    });
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã tạo bot mới. Copy token để chạy bot.')));
    }
  }

  Future<void> _clear() async {
    await context.read<BotService>().clearToken();
    _tokenCtrl.clear();
    setState(() => _bot = null);
  }

  @override
  Widget build(BuildContext context) {
    final bot = _bot;
    return Scaffold(
      appBar: AppBar(title: const Text('Bot')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (bot != null)
            ListTile(
              leading: const Icon(Icons.smart_toy),
              title: Text(bot.displayName),
              subtitle: Text('id: ${bot.id}'),
            ),
          const SizedBox(height: 8),
          const Text('API token của bot (JSON):'),
          const SizedBox(height: 8),
          TextField(
            controller: _tokenCtrl,
            maxLines: 6,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Dán bot token hoặc nhấn "Tạo bot mới"',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton(
                onPressed: _busy ? null : _save,
                child: const Text('Lưu token'),
              ),
              OutlinedButton(
                onPressed: _busy ? null : _create,
                child: const Text('Tạo bot mới'),
              ),
              TextButton(
                onPressed: _busy ? null : _clear,
                child: const Text('Xóa token'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Đổi token sẽ cập nhật liên lạc bot và khóa hội thoại. '
            'Bot token có cùng định dạng với tools/bot_example/gen_token.py.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
