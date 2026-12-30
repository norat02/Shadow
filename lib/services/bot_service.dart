import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../crypto/crypto_service.dart';
import '../crypto/key_manager.dart';
import '../crypto/keystore_service.dart';
import '../models/contact.dart';
import 'contact_service.dart';

/// Manages the bot API token (bot identity) from Settings.
class BotService {
  final KeystoreService keystore;
  final CryptoService crypto;
  final KeyManager keys;
  final ContactService contacts;
  final _uuid = const Uuid();

  BotService({
    required this.keystore,
    required this.crypto,
    required this.keys,
    required this.contacts,
  });

  static const _tokenKey = 'bot_api_token';

  Future<String?> loadToken() => keystore.read(_tokenKey);

  Future<void> clearToken() => keystore.delete(_tokenKey);

  /// Create a new bot identity token (same format as tools/bot_example/gen_token.py).
  Future<String> createToken({String name = 'MyBot'}) async {
    final x = await crypto.generateX25519KeyPair();
    final e = await crypto.generateEd25519KeyPair();
    final token = {
      'id': _uuid.v4(),
      'name': name,
      'x25519PrivateKey': x.privateKeyB64,
      'x25519PublicKey': x.publicKeyB64,
      'ed25519PrivateKey': e.privateKeyB64,
      'ed25519PublicKey': e.publicKeyB64,
    };
    final raw = jsonEncode(token);
    await saveToken(raw);
    return raw;
  }

  /// Parse a bot token (full token JSON or public identity bundle) and
  /// add/update the bot contact. Derives the conversation key for the bot.
  Future<Contact> saveToken(String raw) async {
    final token = _parse(raw);
    final bot = Contact(
      id: token['id'] as String,
      displayName: (token['name'] as String?) ?? 'Bot',
      ed25519PublicKey: token['ed25519PublicKey'] as String,
      x25519PublicKey: token['x25519PublicKey'] as String,
      addedAt: DateTime.now(),
      verified: true,
    );
    await contacts.upsert(bot);
    await keys.deriveConversationKeyFromPeer(
      conversationId: 'conv_${bot.id}',
      peerX25519PublicKeyB64: bot.x25519PublicKey,
    );
    final stored = <String, dynamic>{
      'id': token['id'],
      'name': token['name'] ?? 'Bot',
      'ed25519PublicKey': token['ed25519PublicKey'],
      'x25519PublicKey': token['x25519PublicKey'],
      if (token['ed25519PrivateKey'] != null)
        'ed25519PrivateKey': token['ed25519PrivateKey'],
      if (token['x25519PrivateKey'] != null)
        'x25519PrivateKey': token['x25519PrivateKey'],
    };
    await keystore.write(_tokenKey, jsonEncode(stored));
    return bot;
  }

  Map<String, dynamic> _parse(String raw) {
    final text = raw.trim();
    Map<String, dynamic> m;
    try {
      m = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      // Try base64 identity payload (QR format).
      final decoded =
          jsonDecode(utf8.decode(base64Decode(text))) as Map<String, dynamic>;
      m = {
        'id': decoded['id'],
        'name': decoded['name'],
        'ed25519PublicKey': decoded['ed'],
        'x25519PublicKey': decoded['x'],
      };
    }
    if (m['id'] == null ||
        m['ed25519PublicKey'] == null ||
        m['x25519PublicKey'] == null) {
      throw const FormatException('Bot token không hợp lệ');
    }
    return m;
  }
}
