import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';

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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).invalidQr)));
      _handled = false;
      return;
    }
    final contactService = context.read<ContactService>();
    // derive conversation key from peer x25519
    final km = context.read<KeyManager>();
    await contactService.upsert(contact);
    final convId = 'conv_${contact.id}';
    await km.deriveConversationKeyFromPeer(
      conversationId: convId,
      peerX25519PublicKeyB64: contact.x25519PublicKey,
    );
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).addedContact(contact.displayName))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isLinux || Platform.isWindows) {
      return Scaffold(
        appBar: AppBar(title: Text(AppLocalizations.of(context).scanQrTitle)),
        body: Center(
          child: Text(AppLocalizations.of(context).qrUnsupported),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).scanQrTitle)),
      body: MobileScanner(onDetect: _onDetect),
    );
  }
}
