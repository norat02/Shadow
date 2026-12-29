import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'crypto/crypto_service.dart';
import 'crypto/keystore_service.dart';
import 'crypto/key_manager.dart';
import 'services/backup_service.dart';
import 'services/chat_service.dart';
import 'services/contact_service.dart';
import 'services/identity_service.dart';
import 'qr/qr_pairing_service.dart';
import 'services/session_service.dart';
import 'services/locale_controller.dart';
import 'storage/database_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final keystore = KeystoreService();
  final crypto = CryptoService();
  final keyManager = KeyManager(crypto: crypto, keystore: keystore);
  final db = DatabaseService(keystore: keystore);
  final contacts = ContactService(db);
  final chat = ChatService(db);
  final identity = IdentityService(keyManager);
  final qr = QrPairingService();
  final session = SessionService(
    keys: keyManager,
    crypto: crypto,
    chat: chat,
    contacts: contacts,
    qr: qr,
  );
  final backup = BackupService(crypto);
  final localeController = LocaleController();

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: keystore),
        Provider.value(value: crypto),
        Provider.value(value: keyManager),
        Provider.value(value: db),
        Provider.value(value: contacts),
        Provider.value(value: chat),
        Provider.value(value: identity),
        Provider.value(value: qr),
        Provider.value(value: session),
        Provider.value(value: backup),
        ChangeNotifierProvider.value(value: localeController),
      ],
      child: const ShadowChatApp(),
    ),
  );
}
