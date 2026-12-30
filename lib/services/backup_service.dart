import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:path_provider/path_provider.dart';

import '../crypto/crypto_service.dart';

class BackupService {
  final CryptoService crypto;
  BackupService(this.crypto);

  Future<String> _deriveKey(String passphrase, List<int>? salt) async {
    if (salt == null) {
      // Legacy weak derivation kept for old backups.
      final keyBytes = List<int>.filled(32, 0);
      final p = utf8.encode(passphrase);
      for (var i = 0; i < keyBytes.length; i++) {
        keyBytes[i] = p[i % p.length] ^ (i * 31);
      }
      return base64Encode(keyBytes);
    }
    final pbkdf2 = Pbkdf2.hmacSha256(iterations: 10000, bits: 256);
    final secretKey = await pbkdf2.deriveKeyFromPassword(
      password: passphrase,
      nonce: salt,
    );
    final bytes = await secretKey.extractBytes();
    return base64Encode(bytes);
  }

  Future<String> exportEncrypted(String data, String passphrase) async {
    final salt = crypto.randomBytes(16);
    final keyB64 = await _deriveKey(passphrase, salt);
    final enc = await crypto.aesEncrypt(plaintext: data, keyB64: keyB64);
    final bundle = jsonEncode({
      'c': enc.cipherB64,
      'n': enc.nonceB64,
      'm': enc.macB64,
      's': base64Encode(salt),
    });
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/shadowchat_backup.scbackup');
    await file.writeAsString(bundle);
    return file.path;
  }

  Future<String> importEncrypted(String path, String passphrase) async {
    final file = File(path);
    final bundle = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final saltB64 = bundle['s'] as String?;
    final salt = saltB64 == null ? null : base64Decode(saltB64);
    final keyB64 = await _deriveKey(passphrase, salt);
    return crypto.aesDecrypt(
      cipherB64: bundle['c'] as String,
      nonceB64: bundle['n'] as String,
      macB64: bundle['m'] as String,
      keyB64: keyB64,
    );
  }
}
