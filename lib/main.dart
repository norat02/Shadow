import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'crypto/crypto_service.dart';
import 'crypto/keystore_service.dart';
import 'crypto/key_manager.dart';
import 'services/backup_service.dart';
import 'services/bot_service.dart';
import 'services/chat_service.dart';
import 'services/contact_service.dart';
import 'services/group_service.dart';
import 'services/identity_service.dart';
import 'qr/qr_pairing_service.dart';
import 'services/session_service.dart';
import 'services/locale_controller.dart';
import 'services/theme_controller.dart';
import 'services/rust_service.dart';
import 'services/auto_lock_service.dart';
import 'services/screenshot_guard.dart';
import 'storage/database_service.dart';
import 'frb_generated.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await RustLib.init();
  } catch (e) {
    // Native Rust library not available on this platform/build; continue without it.
    // ignore: avoid_print
    print('RustLib init skipped: $e');
  }
  final keystore = KeystoreService();
  final crypto = CryptoService();
  final keyManager = KeyManager(crypto: crypto, keystore: keystore);
  final db = DatabaseService(keystore: keystore);
  final contacts = ContactService(db);
  final chat = ChatService(db);
  final groups = GroupService(db);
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
  final bots = BotService(
    keystore: keystore,
    crypto: crypto,
    keys: keyManager,
    contacts: contacts,
  );
  final screenshotGuard = ScreenshotGuard(keystore);
  await screenshotGuard.init();
  final autoLock = AutoLockService(keystore);
  await autoLock.init();
  final localeController = LocaleController();
  final themeController = ThemeController(keystore: keystore);
  await themeController.load();
  final rust = RustService();

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: keystore),
        Provider.value(value: crypto),
        Provider.value(value: keyManager),
        Provider.value(value: db),
        Provider.value(value: contacts),
        Provider.value(value: chat),
        Provider.value(value: groups),
        Provider.value(value: identity),
        Provider.value(value: qr),
        Provider.value(value: session),
        Provider.value(value: backup),
        Provider.value(value: bots),
        Provider.value(value: screenshotGuard),
        ChangeNotifierProvider.value(value: autoLock),
        ChangeNotifierProvider.value(value: localeController),
        ChangeNotifierProvider.value(value: themeController),
        Provider.value(value: rust),
      ],
      child: const ShadowChatApp(),
    ),
  );
}
