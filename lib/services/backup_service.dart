import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../crypto/crypto_service.dart';

class BackupService {
  final CryptoService crypto;
  BackupService(this.crypto);

  Future<String> exportEncrypted(String data, String passphrase) async {
    final keyBytes = List<int>.filled(32, 0);
    final p = utf8.encode(passphrase);
    for (var i = 0; i < keyBytes.length; i++) {
      keyBytes[i] = p[i % p.length] ^ (i * 31);
    }
    final keyB64 = base64Encode(keyBytes);
    final enc = await crypto.aesEncrypt(plaintext: data, keyB64: keyB64);
    final bundle = jsonEncode({
      'c': enc.cipherB64,
      'n': enc.nonceB64,
      'm': enc.macB64,
    });
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/shadowchat_backup.scbackup');
    await file.writeAsString(bundle);
    return file.path;
  }

  Future<String> importEncrypted(String path, String passphrase) async {
    final file = File(path);
    final bundle = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final keyBytes = List<int>.filled(32, 0);
    final p = utf8.encode(passphrase);
    for (var i = 0; i < keyBytes.length; i++) {
      keyBytes[i] = p[i % p.length] ^ (i * 31);
    }
    final keyB64 = base64Encode(keyBytes);
    return crypto.aesDecrypt(
      cipherB64: bundle['c'] as String,
      nonceB64: bundle['n'] as String,
      macB64: bundle['m'] as String,
      keyB64: keyB64,
    );
  }
}
