import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../crypto/key_manager.dart';

class KeyManagementScreen extends StatefulWidget {
  const KeyManagementScreen({super.key});
  @override
  State<KeyManagementScreen> createState() => _KeyManagementScreenState();
}

class _KeyManagementScreenState extends State<KeyManagementScreen> {
  final _convId = TextEditingController();

  Future<void> _rotate() async {
    final id = _convId.text.trim();
    if (id.isEmpty) return;
    await context.read<KeyManager>().rotateConversationKey(id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xoay khóa')));
    }
  }

  Future<void> _revoke() async {
    final id = _convId.text.trim();
    if (id.isEmpty) return;
    await context.read<KeyManager>().revokeConversationKey(id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã thu hồi khóa')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quản lý khóa')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _convId,
              decoration: const InputDecoration(labelText: 'ID cuộc trò chuyện'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                ElevatedButton(onPressed: _rotate, child: const Text('Xoay khóa')),
                const SizedBox(width: 12),
                ElevatedButton(onPressed: _revoke, child: const Text('Thu hồi khóa')),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Mỗi cuộc trò chuyện có khóa AES-256 riêng. '
              'Xoay khóa tạo khóa mới (tăng generation). Thu hồi đánh dấu khóa cũ.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
