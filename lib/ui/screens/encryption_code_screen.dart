import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../crypto/key_manager.dart';

/// Shows the conversation's encryption code (visual grid + hex).
/// Blocks screenshots/recording. For groups, only the owner can see it.
class EncryptionCodeScreen extends StatefulWidget {
  const EncryptionCodeScreen({super.key});
  @override
  State<EncryptionCodeScreen> createState() => _EncryptionCodeScreenState();
}

class _EncryptionCodeScreenState extends State<EncryptionCodeScreen> {
  static const _secureChannel = MethodChannel('shadowchat/secure');

  String? _hex;
  List<int>? _bytes;
  String _title = '';
  bool _allowed = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _setSecure(true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _setSecure(false);
    super.dispose();
  }

  Future<void> _setSecure(bool on) async {
    try {
      await _secureChannel.invokeMethod(on ? 'on' : 'off');
    } catch (_) {}
  }

  Future<void> _load() async {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
    final convId = args['conversationId'] as String;
    final isGroup = (args['isGroup'] as bool?) ?? false;
    final ownerId = args['ownerId'] as String?;
    _title = (args['title'] as String?) ?? '';

    final keys = context.read<KeyManager>();
    if (isGroup) {
      final me = await keys.loadIdentity();
      if (me == null || me.id != ownerId) {
        if (mounted) {
          setState(() {
            _allowed = false;
            _loading = false;
          });
        }
        return;
      }
    }

    var ck = await keys.loadConversationKey(convId);
    ck ??= await keys.createConversationKey(convId);
    final bytes = base64Decode(ck.aesKeyBase64);
    final hex = bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    if (mounted) {
      setState(() {
        _bytes = bytes;
        _hex = hex;
        _loading = false;
      });
    }
  }

  String _formatHex(String hex) {
    final pairs = <String>[];
    for (var i = 0; i < hex.length; i += 2) {
      pairs.add(hex.substring(i, i + 2));
    }
    final lines = <String>[];
    for (var i = 0; i < pairs.length; i += 8) {
      final end = (i + 8 < pairs.length) ? i + 8 : pairs.length;
      lines.add(pairs.sublist(i, end).join(' '));
    }
    return lines.join('\n');
  }

  Widget _grid(List<int> bytes) {
    const cell = 12.0;
    const size = 16;
    final children = <Widget>[];
    for (var c = 0; c < size * size; c++) {
      final b = bytes[(c ~/ 8) % bytes.length];
      final bit = (b >> (c % 8)) & 1;
      final color = bit == 1
          ? const Color(0xFF2AABEE)
          : const Color(0xFFE8EEF5);
      children.add(Container(
        width: cell,
        height: cell,
        color: color,
      ));
    }
    return SizedBox(
      width: cell * size,
      height: cell * size,
      child: Wrap(children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mã số mã hóa')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_allowed
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock, size: 48),
                        SizedBox(height: 12),
                        Text(
                          'Chỉ chủ nhóm mới xem được mã số mã hóa của nhóm.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (_bytes != null) _grid(_bytes!),
                      const SizedBox(height: 20),
                      SelectableText(
                        _formatHex(_hex ?? ''),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 15,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Ảnh và chữ này được dịch ra từ mã số mã hóa chat bí mật với $_title. '
                        'Nếu những ký tự trên thiết bị của $_title giống như thế này, '
                        'mã hóa đầu cuối được đảm bảo an toàn.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
    );
  }
}
