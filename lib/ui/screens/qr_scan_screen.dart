import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../qr/qr_pairing_service.dart';
import '../../services/contact_service.dart';
import '../../crypto/key_manager.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});
  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  bool _handled = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    final code = capture.barcodes.isNotEmpty ? capture.barcodes.first.rawValue : null;
    if (code == null) return;
    _handled = true;
    final qr = context.read<QrPairingService>();
    final contact = qr.decodeIdentity(code);
    if (contact == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('QR không hợp lệ')));
      _handled = false;
      return;
    }
    await context.read<ContactService>().upsert(contact);
    final km = context.read<KeyManager>();
    final convId = 'conv_${contact.id}';
    await km.deriveConversationKeyFromPeer(
      conversationId: convId,
      peerX25519PublicKeyB64: contact.x25519PublicKey,
    );
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã thêm ${contact.displayName}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isLinux || Platform.isWindows) {
      return Scaffold(
        appBar: AppBar(title: const Text('Quét QR')),
        body: const Center(
          child: Text('Quét QR không hỗ trợ trên nền tảng này.\nVui lòng dùng Android/iOS/macOS/Web.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Quét QR')),
      body: MobileScanner(onDetect: _onDetect),
    );
  }
}
